package Espi;

import Vector::*;
import ConfigReg::*;
import RegIf::*;
import EspiRegs::*;
import EspiProto::*;

typedef struct {
  Bool lpc;
  Bool target;
} EspiCfg;

interface EspiIfc#(numeric type aw, numeric type dw, numeric type fifoDepth);
  interface RegIf#(aw, dw) regs;
  (* always_ready *) method Bool irq;
endinterface

module mkEspi#(EspiCfg cfg)(EspiIfc#(aw, dw, fifoDepth))
    provisos (Mul#(TDiv#(dw, 8), 8, dw), Add#(_a, 8, aw), Add#(_w0, 32, dw));

  EspiRegsIfc#(aw, dw) r <- mkEspiRegs(EspiRegsCfg { target: cfg.target });

  Integer nDepth = valueOf(fifoDepth);
  Vector#(fifoDepth, Reg#(Bit#(32))) oobFifo <- replicateM(mkConfigReg(0));
  Reg#(Bit#(8))  oobCntR  <- mkConfigReg(0);
  Reg#(Bit#(8))  crcR     <- mkConfigReg(0);
  Reg#(Bit#(32)) postR    <- mkConfigReg(0);
  Reg#(Bool)     alertR   <- mkConfigReg(False);
  Reg#(Bit#(32)) pRxR     <- mkConfigReg(0);
  Reg#(Bit#(8))  pCntR    <- mkConfigReg(0);
  Reg#(Bool)     vwEchoR  <- mkConfigReg(False);
  Reg#(Bool)     oobAckR  <- mkConfigReg(False);

  Reg#(Bool)     oobP[2] <- mkCReg(2, False);
  Reg#(Bit#(32)) oobV[2] <- mkCReg(2, 0);
  Reg#(Bool)     lpcP[2] <- mkCReg(2, False);
  Reg#(Bit#(8))  lpcV[2] <- mkCReg(2, 0);
  Reg#(Bool)     clrP[2] <- mkCReg(2, False);

  Bit#(32) oobRd = 0;
  for (Integer i = 0; i < nDepth; i = i + 1)
    if (r.oob_idx == fromInteger(i)) oobRd = oobFifo[i];

  (* no_implicit_conditions, fire_when_enabled *)
  rule drive_regs;
    Bit#(16) nd16 = fromInteger(nDepth);
    Bool tgtOn = cfg.target && (r.tgt_ctrl[0] == 1'b1);
    r.arch_id_in(32'h0600_006A);
    r.cap_in({ 14'b0, pack(cfg.target), pack(cfg.lpc), nd16 });
    r.version_in(32'h0001_0000);
    r.vw_in_in((tgtOn && r.tgt_ctrl[1] == 1'b1) ? ~r.vw_out : ((r.ctrl[1] == 1'b1) ? r.vw_out : 0));
    r.oob_rx_in(oobRd);
    r.crc_val_in(zeroExtend(crcR));
    r.lpc_post_in(cfg.lpc ? postR : 0);
    r.periph_rx_in(cfg.target ? pRxR : 0);
    r.periph_rsp_in(cfg.target ? { 8'b0, pCntR, 6'b0, pack(oobAckR), pack(vwEchoR || (tgtOn && r.tgt_ctrl[1] == 1'b1)), 4'b0, r.tgt_ctrl[7:4] } : 0);
    r.sts_in({ 16'b0, oobCntR, 6'b0, (oobCntR != 0 ? 1'b1 : 1'b0), pack(alertR) });
  endrule

  rule step_espi;
    if (clrP[0]) begin
      clrP[0] <= False;
      alertR  <= False;
      oobCntR <= 0;
      crcR    <= 0;
      oobAckR <= False;
      vwEchoR <= False;
    end else begin
      if (oobP[0]) begin
        oobP[0] <= False;
        if (oobCntR < fromInteger(nDepth)) begin
          for (Integer i = 0; i < nDepth; i = i + 1)
            if (oobCntR == fromInteger(i)) oobFifo[i] <= oobV[0];
          oobCntR <= oobCntR + 1;
        end
        if (cfg.target && r.tgt_ctrl[0] == 1'b1) begin
          pRxR  <= oobV[0];
          pCntR <= pCntR + 1;
          if (r.tgt_ctrl[2] == 1'b1) oobAckR <= True;
        end
        crcR   <= crc8AtmWord(crcR, oobV[0]);
        alertR <= True;
      end else if (lpcP[0]) begin
        lpcP[0] <= False;
        if (espiIsPostHit(cfg.lpc, r.ctrl[4], r.lpc_addr)) begin
          postR  <= zeroExtend(lpcV[0]);
          if (cfg.target && r.tgt_ctrl[0] == 1'b1) begin
            pRxR  <= { r.lpc_addr[15:0], 8'h0, lpcV[0] };
            pCntR <= pCntR + 1;
            vwEchoR <= (r.tgt_ctrl[1] == 1'b1);
          end
          alertR <= True;
        end
      end
    end
  endrule

  interface RegIf regs;
    method ActionValue#(RegRsp#(dw)) access(RegReq#(aw, dw) req);
      Bit#(8) a = truncate(req.addr);
      if (req.write) begin
        Bit#(32) v = truncate(req.wdata);
        if (a == 8'h0C && r.ctrl[2] == 1'b1) begin
          oobP[1] <= True;
          oobV[1] <= v;
        end else if (a == 8'h24) begin
          lpcP[1] <= True;
          lpcV[1] <= v[7:0];
        end else if (a == 8'h30 && v[0] == 1'b1) begin
          clrP[1] <= True;
        end
      end
      let rsp <- r.regs.access(req);
      return rsp;
    endmethod
  endinterface

  method Bool irq = (r.irq_en != 0) && alertR;
endmodule

endpackage
