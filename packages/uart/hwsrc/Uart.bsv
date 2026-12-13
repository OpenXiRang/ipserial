package Uart;

import FIFOF::*;
import RegIf::*;
import UartRegs::*;

// 恒零的只读寄存器：特性关掉时占位，写进去什么也不发生，综合器整片消掉
function Reg#(t) roReg(t v) =
  interface Reg;
    method t _read = v;
    method Action _write(t x) = noAction;
  endinterface;

// 本包不认识任何总线：对外只给中立的 RegIf，接哪种总线由 wrap 或装配决定。
typedef struct {
  Bool parity;
  Bool flowctrl;
  Bool rs485;
  Bool modbus;
  Bool lin;
  Bool dmaReq;
} UartCfg;

// cts/rts 无论开不开流控都在接口上。类型不能随配置变形，而关掉时它们退化成
// 一个常量输出与一个没人读的输入，综合器会整片消掉，不额外花钱。
interface UartPins;
  (* always_ready, result = "txd" *) method Bit#(1) txd;
  (* always_ready, always_enabled, prefix = "" *)
  method Action rxd((* port = "rxd" *) Bit#(1) v);
  (* always_ready, always_enabled, prefix = "" *)
  method Action cts((* port = "cts_n" *) Bit#(1) v);
  (* always_ready, result = "rts_n" *) method Bit#(1) rts;
endinterface

interface UartRs485Pins;
  (* always_ready, result = "rs485_de" *) method Bit#(1) de;
endinterface

interface UartDmaPins;
  (* always_ready, result = "dma_tx_req" *) method Bit#(1) tx_req;
  (* always_ready, result = "dma_rx_req" *) method Bit#(1) rx_req;
endinterface

interface UartIfc#(numeric type aw, numeric type dw, numeric type fifoDepth);
  interface RegIf#(aw, dw) regs;
  interface UartPins       pins;
  interface UartRs485Pins  rs485;
  interface UartDmaPins    dma;
  (* always_ready *) method Bool irq;
endinterface

function Bit#(16) crc16Modbus(Bit#(16) crc, Bit#(8) b);
  Bit#(16) c = crc ^ zeroExtend(b);
  for (Integer i = 0; i < 8; i = i + 1)
    c = (c[0] == 1) ? ((c >> 1) ^ 16'hA001) : (c >> 1);
  return c;
endfunction

// 队列占用数的宽度：既要放得下深度，也要放得下水线门限那三位
typedef TMax#(TAdd#(TLog#(TAdd#(n, 1)), 1), 4) LevelW#(numeric type n);

module mkUart#(UartCfg cfg)(UartIfc#(aw, dw, fifoDepth))
    provisos (Mul#(TDiv#(dw, 8), 8, dw), Add#(_a, 8, aw),
              Add#(_b, 1, dw), Add#(_c, 8, dw), Add#(_d, 3, dw), Add#(_e, 16, dw),
              Add#(_f, 3, LevelW#(fifoDepth)), Add#(_g, 32, dw));

  UartRegsIfc#(aw, dw, fifoDepth) r <- mkUartRegs(
      UartRegsCfg { parity: cfg.parity, flowctrl: cfg.flowctrl,
                    rs485: cfg.rs485, modbus: cfg.modbus, lin: cfg.lin });

  // 去守卫按端口给，不一刀切：软件那一端走 always_ready 的总线方法，必须无守卫；
  // 硬件那一端走规则，带守卫才对——一刀切 mkUG* 会让规则去 deq 空队列。
  FIFOF#(Bit#(8)) txq <- mkGSizedFIFOF(True,  False, valueOf(fifoDepth));
  FIFOF#(Bit#(8)) rxq <- mkGSizedFIFOF(False, True,  valueOf(fifoDepth));

  // 水线要知道队列里有几个，而 FIFOF 不给计数。入队与出队在不同规则里，
  // 共用一个计数寄存器会让两条规则抢同一个写口——所以各自一个自由计数器，
  // 相减即占用数。计数回绕不影响：宽度够，差值永远小于模。
  Reg#(Bit#(LevelW#(fifoDepth))) txIn  <- mkReg(0);
  Reg#(Bit#(LevelW#(fifoDepth))) txOut <- mkReg(0);
  Reg#(Bit#(LevelW#(fifoDepth))) rxIn  <- mkReg(0);
  Reg#(Bit#(LevelW#(fifoDepth))) rxOut <- mkReg(0);
  Bit#(LevelW#(fifoDepth)) txLevel = txIn - txOut;
  Bit#(LevelW#(fifoDepth)) rxLevel = rxIn - rxOut;

  Reg#(Bit#(16)) txDiv  <- mkReg(0);
  Reg#(Bit#(4))  txBit  <- mkReg(0);      // 0 空闲，1 起始，2..9 数据，之后校验与停止
  Reg#(Bit#(12)) txSh   <- mkReg(12'hFFF);
  Reg#(Bool)     txPend <- mkReg(False);

  Reg#(Bit#(16)) rxDiv  <- mkReg(0);
  Reg#(Bit#(4))  rxBit  <- mkReg(0);
  Reg#(Bit#(8))  rxSh   <- mkReg(0);
  // 关掉校验就不例化这两个。只挡逻辑不挡例化的开关一分钱都不省。
  Reg#(Bit#(1))  rxPar = roReg(0);
  Reg#(Bit#(1))  rxErr = roReg(0);
  if (cfg.parity) begin
    rxPar <- mkReg(0);
    rxErr <- mkReg(0);
  end
  Wire#(Bit#(1)) rxLine <- mkBypassWire;
  Wire#(Bit#(1)) ctsLine <- mkBypassWire;
  Reg#(Bit#(1))  rxSync <- mkReg(1);

  Reg#(Bit#(2))  swIrq      <- mkReg(0);
  Wire#(Bit#(2)) irqSetW    <- mkDWire(0);
  Wire#(Bit#(2)) irqClrW    <- mkDWire(0);
  Wire#(Bool)    mbCrcInitW <- mkDWire(False);
  Wire#(Bool)    mbIdleClrW <- mkDWire(False);
  Wire#(Bool)    linTxBrkW  <- mkDWire(False);
  Wire#(Bool)    linBrkClrW <- mkDWire(False);

  Reg#(Bool)     mbCrcInitPend[2]  <- mkCReg(2, False);
  Reg#(Bool)     mbIdleClrPend[2]  <- mkCReg(2, False);
  Reg#(Bool)     linTxBrkPend[2]   <- mkCReg(2, False);
  Reg#(Bool)     linBrkClrPend[2]  <- mkCReg(2, False);

  rule track_sw_irq;
    swIrq <= (swIrq | irqSetW) & ~irqClrW;
  endrule

  rule mark_proto;
    if (mbCrcInitW)  mbCrcInitPend[1]  <= True;
    if (mbIdleClrW) mbIdleClrPend[1] <= True;
    if (linTxBrkW)  linTxBrkPend[1]  <= True;
    if (linBrkClrW) linBrkClrPend[1] <= True;
  endrule

  // RS-485 DE 尾随延时
  Reg#(Bit#(24)) rs485Trail <- mkReg(0);
  if (cfg.rs485) begin
    rule step_rs485;
      if (r.rs485_ctrl_en == 0) rs485Trail <= 0;
      else if (txBit != 0 || txq.notEmpty)
        rs485Trail <= zeroExtend(r.rs485_ctrl_trail) * (zeroExtend(r.div) + 1);
      else if (rs485Trail != 0)
        rs485Trail <= rs485Trail - 1;
    endrule
  end

  // Modbus-RTU 硬件 CRC-16 与 3.5 字符静默检测
  Reg#(Bit#(16)) mbCrc     = roReg(16'hFFFF);
  Reg#(Bool)     mbIdle    = roReg(False);
  Reg#(Bool)     mbSeen    = roReg(False);
  Reg#(Bit#(22)) mbTimer   = roReg(0);
  RWire#(Bit#(8)) mbRxByte <- mkRWire;
  PulseWire       rxBusyPw <- mkPulseWire;
  if (cfg.modbus) begin
    mbCrc   <- mkReg(16'hFFFF);
    mbIdle  <- mkReg(False);
    mbSeen  <- mkReg(False);
    mbTimer <- mkReg(0);
    rule step_modbus;
      if (mbCrcInitPend[0]) begin
        mbCrc <= 16'hFFFF;
        mbCrcInitPend[0] <= False;
      end else if (r.modbus_ctrl_en == 1 &&& mbRxByte.wget matches tagged Valid .b)
        mbCrc <= crc16Modbus(mbCrc, b);

      if (mbIdleClrPend[0] || r.modbus_ctrl_en == 0) begin
        mbIdle  <= False;
        mbSeen  <= False;
        mbTimer <= 0;
        mbIdleClrPend[0] <= False;
      end else if (isValid(mbRxByte.wget) || rxBusyPw) begin
        mbSeen  <= True;
        mbTimer <= 38 * (zeroExtend(r.div) + 1);
      end else if (mbSeen && mbTimer != 0) begin
        if (mbTimer == 1) begin
          mbIdle <= True;
          mbSeen <= False;
        end
        mbTimer <= mbTimer - 1;
      end
    endrule
  end

  // LIN Break 发送与检测
  Reg#(Bit#(20)) linTxCnt = roReg(0);
  Reg#(Bit#(20)) linRxCnt = roReg(0);
  Reg#(Bool)     linRxBrk = roReg(False);
  if (cfg.lin) begin
    linTxCnt <- mkReg(0);
    linRxCnt <- mkReg(0);
    linRxBrk <- mkReg(False);
    rule step_lin;
      if (r.lin_ctrl_en == 0) begin
        linTxCnt <= 0;
        linRxCnt <= 0;
        linRxBrk <= False;
        linTxBrkPend[0]  <= False;
        linBrkClrPend[0] <= False;
      end else begin
        if (linTxBrkPend[0] && linTxCnt == 0) begin
          linTxCnt <= 13 * (zeroExtend(r.div) + 1);
          linTxBrkPend[0] <= False;
        end else if (linTxCnt != 0)
          linTxCnt <= linTxCnt - 1;

        if (linBrkClrPend[0]) begin
          linRxBrk <= False;
          linBrkClrPend[0] <= False;
        end else if (rxLine == 0 && linRxCnt >= 11 * (zeroExtend(r.div) + 1))
          linRxBrk <= True;
        if (rxLine == 0) begin
          Bit#(20) thr = 11 * (zeroExtend(r.div) + 1);
          if (linRxCnt < thr) linRxCnt <= linRxCnt + 1;
        end else begin
          linRxCnt <= 0;
        end
      end
    endrule
  end

  Bit#(1) parEn  = cfg.parity   ? r.txctrl_pariten : 0;
  Bit#(1) parSel = cfg.parity   ? r.txctrl_paritysel : 0;
  Bool    txOk   = !cfg.flowctrl || r.txctrl_ctsen == 0 || ctsLine == 0;

  // 一帧几拍：起始 + 8 数据 + 可选校验 + 一或两个停止
  Bit#(4) txLast = 10 + zeroExtend(r.txctrl_nstop) + zeroExtend(parEn);

  // swmod 的脉冲与寄存器的新值差一拍：脉冲在写的当拍发出，寄存器下一拍才有新值。
  // 两件事必须分成两条规则——读脉冲逼着排在总线方法之后，读寄存器逼着排在之前，
  // 写一条里就是 G0021 自相矛盾。拆开之后次序是「入队 -> 总线方法 -> 记脉冲」。
  rule txEnq (txPend && txq.notFull);
    txq.enq(r.txdata_data);
    txIn <= txIn + 1;
  endrule

  rule txMark;
    txPend <= r.txdata_data_wr;
  endrule

  // 取数单列一条规则。写在下面那条的分支里的话，`first`/`deq` 的隐式条件会被
  // **提升到整条规则**——队列一空，连移位都停了，最后一个字节发一半就断在线上。
  // 自环测试逮到的就是这个：前三个字节好好的，第四个收回来是全零。
  rule txLoad (r.txctrl_txen == 1 && txBit == 0 && txOk);
    Bit#(8) d = txq.first;
    Bit#(1) p = (parSel == 1) ? ~(^d) : (^d);   // 0 偶校验，1 奇校验
    // 低位先出：起始 + 数据 + 校验(或第一个停止) + 停止
    txSh  <= {2'b11, (parEn == 1) ? p : 1'b1, d, 1'b0};
    txq.deq;
    txOut <= txOut + 1;
    txBit <= 1;
    txDiv <= r.div;
  endrule

  rule txShift (r.txctrl_txen == 1 && txBit != 0);
    if (txDiv == 0) begin
      txSh  <= {1'b1, txSh[11:1]};
      txDiv <= r.div;
      txBit <= (txBit == txLast) ? 0 : txBit + 1;
    end else
      txDiv <= txDiv - 1;
  endrule

  rule rxSample (r.rxctrl_rxen == 1);
    if (rxBit != 0) rxBusyPw.send;
    rxSync <= rxLine;
    if (rxBit == 0) begin
      // 起始位下降沿：半个位时间之后落在位中央
      if (rxSync == 1 && rxLine == 0) begin
        rxBit <= 1;
        rxDiv <= r.div >> 1;
        rxErr <= 0;
      end
    end else if (rxDiv == 0) begin
      rxDiv <= r.div;
      if (rxBit >= 2 && rxBit <= 9)
        rxSh <= {rxLine, rxSh[7:1]};
      if (cfg.parity && parEn == 1 && rxBit == 10)
        rxPar <= rxLine;
      Bit#(4) last = (cfg.parity && parEn == 1) ? 11 : 10;
      // 起始位走到中点还是高：那是毛刺，不是一帧的开头。不挡的话，线上一个
      // 一拍宽的低脉冲就会开一帧，随后把空闲的高电平当数据收满八位，
      // 凭空造出一个 0xFF。手册 18.1 要的是 16 倍过采样加每位 2/3 多数表决，
      // 这里先把最容易踩的这一下挡住。
      if (rxBit == 1 && rxLine == 1)
        rxBit <= 0;
      else if (rxBit == last) begin
        Bit#(1) want = (parSel == 1) ? ~(^rxSh) : (^rxSh);
        if (cfg.parity && parEn == 1 && rxPar != want) rxErr <= 1;
        else if (rxq.notFull) begin
          rxq.enq(rxSh);
          rxIn <= rxIn + 1;
          if (cfg.modbus) mbRxByte.wset(rxSh);
        end
        rxBit <= 0;
      end else
        rxBit <= rxBit + 1;
    end else
      rxDiv <= rxDiv - 1;
  endrule

  // volatile 字段：没有存储，硬件每拍驱动
  rule status;
    r.txdata_full_in(txq.notFull ? 0 : 1);
    r.rxdata_data_in(rxq.first);
    r.rxdata_empty_in(rxq.notEmpty ? 0 : 1);
    // SiFive 的水线语义：发送队列**少于**门限才叫，接收队列**多于**门限才叫。
    // 原来只看队列空不空，两个门限寄存器写得进去却什么也不改变。
    r.ip_txwm_in((txLevel < zeroExtend(r.txctrl_txcnt) || swIrq[0] == 1) ? 1 : 0);
    r.ip_rxwm_in((rxLevel > zeroExtend(r.rxctrl_rxcnt) || swIrq[1] == 1) ? 1 : 0);
    if (cfg.parity) r.rxdata_parerr_in(rxErr);
    if (cfg.modbus) begin
      r.modbus_ctrl_idle_in(pack(mbIdle));
      r.modbus_crc_in(mbCrc);
    end
    if (cfg.lin) r.lin_ctrl_rx_brk_in(pack(linRxBrk));
  endrule

  Bit#(8) d8 = fromInteger(valueOf(fifoDepth));
  Bit#(32) capBits = {
    d8, 18'h0,
    pack(cfg.dmaReq), pack(cfg.lin), pack(cfg.modbus),
    pack(cfg.rs485), pack(cfg.flowctrl), pack(cfg.parity)
  };
  rule drive_id;
    r.arch_id_in(32'h0600_0004);
    r.cap_in(capBits);
    r.version_in(32'h0001_0000);
  endrule

  // swacc：软件读过 rxdata 就弹一个。这一条同拍成立，因为 deq 是动作不是取值。
  rule rxPop (r.rxdata_data_rd && rxq.notEmpty);
    rxq.deq;
    rxOut <= rxOut + 1;
  endrule

  interface RegIf regs;
    method ActionValue#(RegRsp#(dw)) access(RegReq#(aw, dw) req);
      if (req.write && req.wstrb[0] == 1) begin
        Bit#(8) a = truncate(req.addr);
        if (cfg.modbus && a == 8'h24) begin
          if (req.wdata[1] == 1) mbCrcInitW <= True;
          if (req.wdata[2] == 1) mbIdleClrW <= True;
        end
        if (cfg.lin && a == 8'h2C) begin
          if (req.wdata[1] == 1) linTxBrkW  <= True;
          if (req.wdata[2] == 1) linBrkClrW <= True;
        end
        if (a == 8'h30) irqSetW <= req.wdata[1:0];
        if (a == 8'h34) irqClrW <= req.wdata[1:0];
      end
      let rsp <- r.regs.access(req);
      return rsp;
    endmethod
  endinterface
  interface UartPins pins;
    // 手册 18.6：txen 清掉时发送被抑制，**txd 驱成高**。只停住移位是不够的
    // ——线上会停在半个字节的那一位上，对端看到的是假电平。
    method Bit#(1) txd =
      (cfg.lin && linTxCnt != 0) ? 0
      : ((r.txctrl_txen == 0 || txBit == 0) ? 1 : txSh[0]);
    method Action rxd(Bit#(1) v); rxLine <= v; endmethod
    method Action cts(Bit#(1) v); ctsLine <= v; endmethod
    // 低有效：队列还收得下就拉低，请对端继续发
    method Bit#(1) rts = (cfg.flowctrl && rxq.notFull) ? 0 : 1;
  endinterface
  interface UartRs485Pins rs485;
    method Bit#(1) de;
      Bool active = cfg.rs485 && r.rs485_ctrl_en == 1
                 && (txBit != 0 || txq.notEmpty || rs485Trail != 0);
      return pack(active) ^ (cfg.rs485 ? r.rs485_ctrl_pol : 0);
    endmethod
  endinterface
  interface UartDmaPins dma;
    method Bit#(1) tx_req = pack(cfg.dmaReq && txLevel < zeroExtend(r.txctrl_txcnt));
    method Bit#(1) rx_req = pack(cfg.dmaReq && rxLevel > zeroExtend(r.rxctrl_rxcnt));
  endinterface
  // volatile 字段是单向的：硬件驱动、软件只读，硬件不该读回自己驱动的值。
  // 中断直接从 FIFO 状态算，与喂给 ip 寄存器的是同一个表达式。
  method Bool irq =
    ((r.ie_txwm == 1) && (txLevel < zeroExtend(r.txctrl_txcnt) || swIrq[0] == 1))
    || ((r.ie_rxwm == 1) && (rxLevel > zeroExtend(r.rxctrl_rxcnt) || swIrq[1] == 1));
endmodule

endpackage
