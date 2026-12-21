package Iso7816;

import ConfigReg::*;
import RegIf::*;
import Iso7816Regs::*;
import IsoFrame::*;

typedef struct {
  Bool t1;
  Bool card;
} Iso7816Cfg;

interface Iso7816Ifc#(numeric type aw, numeric type dw, numeric type fifoDepth);
  interface RegIf#(aw, dw) regs;
  (* always_ready *) method Bool irq;
endinterface

module mkIso7816#(Iso7816Cfg cfg)(Iso7816Ifc#(aw, dw, fifoDepth))
    provisos (Mul#(TDiv#(dw, 8), 8, dw), Add#(_a, 8, aw), Add#(_w0, 32, dw));

  Iso7816RegsIfc#(aw, dw) r <- mkIso7816Regs(Iso7816RegsCfg { card: cfg.card });

  Integer nDepth = valueOf(fifoDepth);
  Reg#(Bit#(8))  rxR      <- mkConfigReg(0);
  Reg#(Bit#(1))  rxParR   <- mkConfigReg(0);
  Reg#(Bool)     rxValR   <- mkConfigReg(False);
  Reg#(Bool)     atrR     <- mkConfigReg(False);
  Reg#(Bool)     parOkR   <- mkConfigReg(False);
  Reg#(Bit#(8))  lrcR     <- mkConfigReg(0);
  Reg#(Bit#(8))  cntR     <- mkConfigReg(0);
  Reg#(UInt#(3)) apduPosR <- mkConfigReg(0);
  Reg#(Bit#(8))  apduInsR <- mkConfigReg(0);
  Reg#(Bit#(8))  apduCntR <- mkConfigReg(0);
  Reg#(Bit#(16)) cardSwR  <- mkConfigReg(0);

  Reg#(Bool)    txP[2] <- mkCReg(2, False);
  Reg#(Bit#(8)) txV[2] <- mkCReg(2, 0);
  Reg#(Bool)    atrP[2] <- mkCReg(2, False);

  (* no_implicit_conditions, fire_when_enabled *)
  rule drive_regs;
    Bit#(16) nd16 = fromInteger(nDepth);
    r.arch_id_in(32'h0600_0078);
    r.cap_in({ 14'b0, pack(cfg.card), pack(cfg.t1), nd16 });
    r.version_in(32'h0001_0000);
    r.rx_byte_in({ 22'b0, pack(rxValR), rxParR, rxR });
    r.lrc_val_in(cfg.t1 ? zeroExtend(lrcR) : 0);
    r.card_rsp_in(cfg.card ? { apduCntR, apduInsR, cardSwR } : 0);
    r.sts_in({ 16'b0, cntR, 5'b0, pack(parOkR), pack(rxValR), pack(atrR) });
  endrule

  rule step_iso;
    if (atrP[0] && r.etu_div != 0) begin
      atrP[0] <= False;
      rxR     <= isoDirectTs;
      rxParR  <= isoEvenPar(isoDirectTs);
      rxValR  <= True;
      atrR    <= True;
      parOkR  <= True;
      lrcR    <= 0;
      apduPosR <= 0;
      cntR    <= cntR + 1;
    end else if (txP[0]) begin
      txP[0] <= False;
      Bit#(8) b = txV[0];
      Bit#(1) ep = isoEvenPar(b);
      if (r.ctrl[1] == 1'b1) begin
        rxR    <= b;
        rxParR <= ep;
        rxValR <= True;
        parOkR <= isoParOk(b, ep);
      end
      if (cfg.card && r.card_ctrl[0] == 1'b1) begin
        // Card-side APDU header collector: CLA INS P1 P2 -> responds SW1/SW2 = 90 00
        if (apduPosR == 1) apduInsR <= b;
        if (apduPosR == 3) begin
          cardSwR  <= 16'h9000;
          apduCntR <= apduCntR + 1;
          apduPosR <= 0;
        end else begin
          apduPosR <= apduPosR + 1;
        end
      end
      if (cfg.t1 && r.ctrl[2] == 1'b1) lrcR <= isoLrcStep(lrcR, b);
      cntR <= cntR + 1;
    end
  endrule

  interface RegIf regs;
    method ActionValue#(RegRsp#(dw)) access(RegReq#(aw, dw) req);
      Bit#(8) a = truncate(req.addr);
      if (req.write && r.ctrl[0] == 1'b1) begin
        Bit#(32) v = truncate(req.wdata);
        if (a == 8'h08) begin
          txP[1] <= True;
          txV[1] <= v[7:0];
        end else if (a == 8'h0C && v[0] == 1'b1) begin
          atrP[1] <= True;
        end
      end
      let rsp <- r.regs.access(req);
      return rsp;
    endmethod
  endinterface

  method Bool irq = rxValR && (r.ctrl[3] == 1'b1);
endmodule

endpackage
