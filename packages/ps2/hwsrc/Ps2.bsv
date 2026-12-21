package Ps2;

// PS/2 主机。两根线先过两级同步，再按 Chapweske《The PS/2 Mouse/Keyboard Protocol》走：
//   收：设备出时钟，主机在下降沿采样，攒满 11 位（起始 0、8 位低位先出、奇校验、停止 1）
//   发：主机拉低时钟至少 100 微秒抑制通信，拉低数据、放开时钟作请求发送；设备出时钟，主机在
//       每个下降沿换一位，第 11 个时钟看设备拉没拉低数据作应答。设备 15 毫秒内不出时钟、
//       或者整包 2 毫秒内发不完，都算发送失败
// 节拍、收、发写的是同一批寄存器，所以合成一条规则；各分支先攒进局部变量，最后只写一次。

import RegIf::*;
import Ps2Regs::*;

typedef struct {
  Bool tx;
  Bool device;
} Ps2Cfg;

interface Ps2Pins;
  (* always_ready, result = "clk_pull" *)  method Bit#(1) clk_pull;
  (* always_ready, result = "data_pull" *) method Bit#(1) data_pull;
  (* always_ready, always_enabled, prefix = "" *)
  method Action clk_in((* port = "clk_i" *) Bit#(1) v);
  (* always_ready, always_enabled, prefix = "" *)
  method Action data_in((* port = "data_i" *) Bit#(1) v);
endinterface

interface Ps2Ifc#(numeric type aw, numeric type dw);
  interface RegIf#(aw, dw) regs;
  interface Ps2Pins         pins;
  (* always_ready *) method Bool irq;
endinterface

typedef enum { Idle, Inhibit, Rts, Bits, Ack, Release } TxSt deriving (Bits, Eq);

module mkPs2#(Ps2Cfg cfg)(Ps2Ifc#(aw, dw))
    provisos (Mul#(TDiv#(dw, 8), 8, dw), Add#(_a, 8, aw), Add#(_b, 1, dw),
              Add#(_c, 8, dw), Add#(_d, 16, dw), Add#(_e, 32, dw));

  Ps2RegsIfc#(aw, dw) r <- mkPs2Regs(Ps2RegsCfg { tx: cfg.tx, device: cfg.device });

  // 恒值的只读寄存器：特性关掉时占位，综合器整片消掉
  function Reg#(t) roReg(t v) = interface Reg;
    method t _read = v;
    method Action _write(t x) = noAction;
  endinterface;

  Wire#(Bit#(1)) clkIn  <- mkBypassWire;
  Wire#(Bit#(1)) dataIn <- mkBypassWire;
  // 写脉冲在总线方法之后才有，而引擎要在它之前读寄存器：隔一拍，由 CReg 递过去
  Reg#(Maybe#(Bit#(8))) pend[2] <- mkCReg(2, tagged Invalid);

  Reg#(Bit#(2))   cs    <- mkReg(2'b11);
  Reg#(Bit#(2))   dsy   <- mkReg(2'b11);
  Reg#(Bit#(1))   cPrev <- mkReg(1);
  Reg#(Bit#(16))  sub   <- mkReg(0);

  Reg#(UInt#(4))  rk    <- mkReg(0);
  Reg#(Bit#(10))  rsh   <- mkReg(0);
  Reg#(UInt#(12)) gap   <- mkReg(0);
  Reg#(Bit#(8))   rx    <- mkReg(0);

  Reg#(TxSt)      st    = roReg(Idle);
  Reg#(UInt#(16)) tc    = roReg(0);
  Reg#(UInt#(4))  tk    = roReg(0);
  Reg#(Bit#(10))  tsh   = roReg(0);
  Reg#(Bit#(1))   cPull = roReg(0);
  Reg#(Bit#(1))   dPull = roReg(0);
  if (cfg.tx) begin
    st    <- mkReg(Idle);
    tc    <- mkReg(0);
    tk    <- mkReg(0);
    tsh   <- mkReg(0);
    cPull <- mkReg(0);
    dPull <- mkReg(0);
  end

  Reg#(Bool)  swIrq   <- mkReg(False);
  Wire#(Bool) irqSetW <- mkDWire(False);
  Wire#(Bool) irqClrW <- mkDWire(False);

  // ---- PS/2 Device / Keyboard-Mouse responder (active when cfg.device && dev_ctrl.en == 1) ----
  Reg#(Bool)     devTxGo[2] <- mkCReg(2, False);
  Reg#(Bit#(16)) devSub     <- mkReg(0);
  Reg#(UInt#(8)) devHalfCnt <- mkReg(0);
  Reg#(Bit#(3))  devSt      <- mkReg(0); // 0=Idle, 1=TxClk, 2=RxClk, 3=RxAck, 4=AutoQ
  Reg#(UInt#(4)) devBit     <- mkReg(0);
  Reg#(Bit#(11)) devSh      <- mkReg(0);
  Reg#(Bit#(1))  devCkPull  <- mkReg(0);
  Reg#(Bit#(1))  devDaPull  <- mkReg(0);
  Reg#(Bit#(8))  devRxR     <- mkReg(0);
  Reg#(Bit#(8))  devAuto0   <- mkReg(0);
  Reg#(Bit#(8))  devAuto1   <- mkReg(0);
  Reg#(UInt#(2)) devAutoN   <- mkReg(0);
  Reg#(Bool)     devRtsSaw  <- mkReg(False);
  Reg#(Bit#(2))  devCs      <- mkReg(2'b11);
  Reg#(Bit#(2))  devDs      <- mkReg(2'b11);

  rule track_sw_irq;
    if (irqClrW) swIrq <= False;
    else if (irqSetW) swIrq <= True;
  endrule

  rule drive_id;
    r.arch_id_in(32'h0600_000C);
    r.cap_in({ 30'h0, pack(cfg.device), pack(cfg.tx) });
    r.version_in(32'h0001_0000);
  endrule

  rule mark;
    if (r.txd_wr) pend[1] <= tagged Valid r.txd_wr_val;
    if (cfg.device && r.dev_ctrl_tx_go_wr && r.dev_ctrl_tx_go_wr_val == 1) devTxGo[1] <= True;
  endrule

  rule dev_engine (cfg.device);
    Bit#(1) c = devCs[1];
    Bit#(1) d = devDs[1];
    devCs <= { devCs[0], clkIn };
    devDs <= { devDs[0], dataIn };
    Bool us = (devSub >= r.tick);
    devSub <= us ? 0 : (devSub + 1);
    devTxGo[0] <= False;

    if (r.dev_ctrl_en == 0) begin
      devSt     <= 0;
      devCkPull <= 0;
      devDaPull <= 0;
      devRtsSaw <= False;
      devAutoN  <= 0;
    end else begin
      case (devSt)
        0: begin
          Bit#(1) nck = 0;
          Bit#(1) nda = 0;
          // Host RTS: clock pulled low (inhibit >=100us) then released while data is low
          if (c == 0) begin
            devRtsSaw <= True;
          end else if (devRtsSaw && c == 1 && d == 0) begin
            devRtsSaw  <= False;
            devSt      <= 2;
            devBit     <= 0;
            devHalfCnt <= 0;
            devSh      <= 0;
          end else if (devAutoN != 0) begin
            Bit#(8) ab = (devAutoN == 2) ? devAuto0 : devAuto1;
            if (devAutoN == 2) begin
              devAuto0 <= devAuto1;
              devAutoN <= 1;
            end else begin
              devAutoN <= 0;
            end
            devSh      <= { 1'b1, ~(^ab), ab, 1'b0 };
            devSt      <= 1;
            devBit     <= 0;
            devHalfCnt <= 0;
            nda        = 1; // start bit = 0
          end else if (devTxGo[0]) begin
            Bit#(8) tb = r.dev_txd;
            devSh      <= { 1'b1, ~(^tb), tb, 1'b0 };
            devSt      <= 1;
            devBit     <= 0;
            devHalfCnt <= 0;
            nda        = 1; // start bit = 0
          end
          devCkPull <= nck;
          devDaPull <= nda;
        end
        1: begin
          // Device->Host transmit: 40us low / 40us high clock (~12.5 kHz); data valid on falling edge
          if (us) begin
            if (devHalfCnt == 39) begin
              devHalfCnt <= 0;
              if (devCkPull == 0) begin
                devCkPull <= 1; // falling edge (host samples)
              end else begin
                devCkPull <= 0; // rising edge (update next bit)
                if (devBit == 10) begin
                  devSt     <= 0;
                  devDaPull <= 0;
                  r.dev_stat_txdone_set(1);
                end else begin
                  devBit    <= devBit + 1;
                  devDaPull <= ~devSh[devBit + 1];
                end
              end
            end else devHalfCnt <= devHalfCnt + 1;
          end
        end
        2: begin
          // Host->Device receive: generate 10 clocks, sample data on rising edge (after host updates on falling edge)
          if (us) begin
            if (devHalfCnt == 39) begin
              devHalfCnt <= 0;
              if (devCkPull == 0) begin
                devCkPull <= 1; // falling edge (host shifts next bit)
              end else begin
                devCkPull <= 0; // rising edge (device samples)
                devSh <= { d, devSh[10:1] };
                if (devBit == 9) begin
                  devSt  <= 3;
                  devBit <= 0;
                  devDaPull <= 1; // drive ACK low before 11th clock
                end else devBit <= devBit + 1;
              end
            end else devHalfCnt <= devHalfCnt + 1;
          end
        end
        3: begin
          // 11th clock ACK pulse, then queue auto-reply for 0xFF Reset / 0xF2 Read ID
          if (us) begin
            if (devHalfCnt == 39) begin
              devHalfCnt <= 0;
              if (devCkPull == 0) begin
                devCkPull <= 1;
              end else begin
                Bit#(8) cmd = devSh[8:1];
                devCkPull <= 0;
                devDaPull <= 0;
                devRxR    <= cmd;
                r.dev_stat_rxv_set(1);
                if (cmd == 8'hFF) begin
                  devAuto0 <= 8'hFA;
                  devAuto1 <= 8'hAA;
                  devAutoN <= 2;
                  r.dev_stat_bat_sent_set(1);
                end else if (cmd == 8'hF2) begin
                  devAuto0 <= 8'hFA;
                  devAuto1 <= 8'hAB;
                  devAutoN <= 2;
                end
                devSt <= 0;
              end
            end else devHalfCnt <= devHalfCnt + 1;
          end
        end
        default: devSt <= 0;
      endcase
    end
  endrule

  rule engine (!(cfg.device && r.dev_ctrl_en == 1));
    Bit#(1) c  = cs[1];
    Bit#(1) dd = dsy[1];
    cs    <= {cs[0], clkIn};
    dsy   <= {dsy[0], dataIn};
    cPrev <= c;
    Bool fall = cPrev == 1 && c == 0;
    // 判「不小于」不判「等于」：tick 改小时计数可能已经越过新值，等于要等 16 位回绕
    Bool us   = sub >= r.tick;
    Bit#(16) nsub = us ? 0 : sub + 1;
    pend[0] <= tagged Invalid;

    UInt#(4)  nrk  = rk;
    Bit#(10)  nrsh = rsh;
    UInt#(12) ngap = gap;
    TxSt      nst  = st;
    UInt#(16) ntc  = tc;
    UInt#(4)  ntk  = tk;
    Bit#(1)   ncp  = cPull;
    Bit#(1)   ndp  = dPull;
    Bool rxOk = False;
    Bool rxBad = False;
    Bool txOk = False;
    Bool txBad = False;

    if (r.ctrl_en == 1) begin
      case (st)
        Idle: begin
          ncp = 0; ndp = 0;
          if (fall) begin
            ngap = 0;
            if (rk == 10) begin
              Bit#(11) f = {dd, rsh};
              if (f[0] == 0 && f[10] == 1 && (^f[9:1]) == 1) begin rx <= f[8:1]; rxOk = True; end
              else rxBad = True;
              nrk = 0;
            end else begin
              nrsh = {dd, rsh[9:1]};
              nrk = rk + 1;
            end
          end else if (us && rk != 0) begin
            // 两毫秒等不到下一个时钟，丢掉这半截帧，免得之后每一帧都错位
            if (gap == 2000) nrk = 0; else ngap = gap + 1;
          end
          // 时钟从这一拍就拉低、节拍从头数：引脚比状态晚一拍，节拍又可能数到一半，
          // 不这样抑制只有 99 微秒多一点，规范要求至少 100
          if (pend[0] matches tagged Valid .b &&& cfg.tx) begin
            tsh <= {1'b1, ~(^b), b};
            nst = Inhibit; ntc = 0; nrk = 0; ncp = 1; nsub = 0;
          end
        end
        // 抑制：拉低时钟 100 微秒
        Inhibit: begin
          ncp = 1;
          if (us) begin
            if (tc == 99) begin nst = Rts; ntc = 0; ncp = 0; ndp = 1; end
            else ntc = tc + 1;
          end
        end
        // 请求发送：数据拉着、时钟放开，等设备的第一个下降沿，换上第 0 位
        Rts: begin
          if (fall) begin ndp = ~tsh[0]; ntk = 1; nst = Bits; ntc = 0; end
          else if (us) begin
            if (tc == 14999) txBad = True; else ntc = tc + 1;
          end
        end
        // 每个下降沿换一位：第 1 到 7 位数据、校验、停止（停止位是 1，就是放开数据）
        Bits: begin
          if (fall) begin
            ndp = ~tsh[tk];
            if (tk == 9) nst = Ack;
            ntk = tk + 1;
          end
          if (us) begin
            if (tc == 1999) txBad = True; else ntc = tc + 1;
          end
        end
        // 第 11 个时钟：设备拉低数据就是应答
        Ack: begin
          if (fall) begin
            if (dd == 0) nst = Release; else txBad = True;
          end else if (us) begin
            if (tc == 1999) txBad = True; else ntc = tc + 1;
          end
        end
        Release: begin
          if (c == 1 && dd == 1) begin nst = Idle; txOk = True; end
        end
      endcase
      if (txBad) begin nst = Idle; ncp = 0; ndp = 0; end
    end else begin
      nst = Idle; ncp = 0; ndp = 0; nrk = 0;
    end

    sub   <= nsub;
    rk    <= nrk;
    rsh   <= nrsh;
    gap   <= ngap;
    st    <= nst;
    tc    <= ntc;
    tk    <= ntk;
    cPull <= ncp;
    dPull <= ndp;
    if (rxOk)  r.status_rxv_set(1);
    if (rxBad) r.status_rxerr_set(1);
    if (txOk)  r.status_txdone_set(1);
    if (txBad) r.status_txerr_set(1);
  endrule

  rule show;
    r.rxd_in(rx);
    r.status_busy_in(st != Idle ? 1 : 0);
    r.dev_rxd_in(cfg.device ? devRxR : 0);
  endrule

  interface RegIf regs;
    method ActionValue#(RegRsp#(dw)) access(RegReq#(aw, dw) req);
      if (req.write && req.wstrb[0] == 1) begin
        Bit#(8) a = truncate(req.addr);
        if (a == 8'h14 && req.wdata[0] == 1) irqSetW <= True;
        if (a == 8'h18 && req.wdata[0] == 1) irqClrW <= True;
      end
      let rsp <- r.regs.access(req);
      return rsp;
    endmethod
  endinterface
  interface Ps2Pins pins;
    method Bit#(1) clk_pull  = (cfg.device && r.dev_ctrl_en == 1) ? devCkPull : cPull;
    method Bit#(1) data_pull = (cfg.device && r.dev_ctrl_en == 1) ? devDaPull : dPull;
    method Action clk_in(Bit#(1) v); clkIn._write(v); endmethod
    method Action data_in(Bit#(1) v); dataIn._write(v); endmethod
  endinterface
  method Bool irq = ((swIrq || r.status_rxv == 1 || r.status_rxerr == 1 ||
                      r.status_txdone == 1 || r.status_txerr == 1) && r.ctrl_ien == 1)
                 || (cfg.device && r.dev_ctrl_ien == 1 && (r.dev_stat_rxv == 1 || r.dev_stat_txdone == 1 || r.dev_stat_bat_sent == 1));
endmodule

endpackage
