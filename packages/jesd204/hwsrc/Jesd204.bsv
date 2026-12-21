package Jesd204;

import ConfigReg::*;
import RegIf::*;
import JesdFrame::*;
import Jesd204Regs::*;

typedef struct {
  Bool scramble;
  Bool rx;
} Jesd204Cfg deriving (Bits, Eq);

interface Jesd204Ifc#(numeric type aw, numeric type dw, numeric type lanes);
  interface RegIf#(aw, dw) regs;
  (* always_ready *) method Bool irq;
endinterface

module mkJesd204#(Jesd204Cfg cfg)(Jesd204Ifc#(aw, dw, lanes))
    provisos (Mul#(TDiv#(dw, 8), 8, dw), Add#(_a, 8, aw), Add#(_w0, 32, dw));

  Jesd204RegsIfc#(aw, dw) r <- mkJesd204Regs(Jesd204RegsCfg { rx: cfg.rx });
  Integer nLanes = valueOf(lanes);
  Bit#(16) nl16 = fromInteger(nLanes);

  Reg#(Bit#(2))  linkStR  <- mkConfigReg(0);
  Reg#(Bit#(15)) lfsrR    <- mkConfigReg(15'h7FFF);
  Reg#(Bit#(15)) rxLfsrR  <- mkConfigReg(15'h7FFF);
  Reg#(Bit#(16)) frameR   <- mkConfigReg(0);
  Reg#(Bit#(16)) rxSampR  <- mkConfigReg(0);
  Reg#(Bool)     encDoneR <- mkConfigReg(False);

  Reg#(Bool)     cmdP[2] <- mkCReg(2, False);
  Reg#(Bit#(8))  cmdV[2] <- mkCReg(2, 0);

  (* no_implicit_conditions, fire_when_enabled *)
  rule drive_regs;
    Bool synced = (linkStR == 2'd2);
    r.arch_id_in(32'h0600_008A);
    r.cap_in({ 14'b0, pack(cfg.rx), pack(cfg.scramble), nl16 });
    r.version_in(32'h0001_0000);
    r.frame_out_in(zeroExtend(frameR));
    r.rx_sample_in(cfg.rx ? zeroExtend(rxSampR) : 0);
    r.sts_in({ 28'b0, pack(cfg.scramble), pack(synced), linkStR });
  endrule

  rule step_jesd (cmdP[0]);
    cmdP[0] <= False;
    Bit#(8) c = cmdV[0];
    if (c == 8'h03) begin
      linkStR  <= 0;
      lfsrR    <= 15'h7FFF;
      rxLfsrR  <= 15'h7FFF;
      frameR   <= 0;
      rxSampR  <= 0;
      encDoneR <= False;
    end else if (c == 8'h01) begin
      linkStR <= jesdStepState(linkStR, r.rx_char[7:0], r.rx_char[8] == 1'b1);
    end else if (c == 8'h02) begin
      let res = jesdScramble16(cfg.scramble, lfsrR, r.tx_sample[15:0]);
      frameR   <= tpl_1(res);
      lfsrR    <= tpl_2(res);
      encDoneR <= True;
    end else if (c == 8'h04 && cfg.rx) begin
      let res = jesdScramble16(cfg.scramble, rxLfsrR, r.tx_sample[15:0]);
      rxSampR  <= tpl_1(res);
      rxLfsrR  <= tpl_2(res);
      encDoneR <= True;
    end
  endrule

  interface RegIf regs;
    method ActionValue#(RegRsp#(dw)) access(RegReq#(aw, dw) req);
      Bit#(8) a = truncate(req.addr);
      if (req.write && r.ctrl[0] == 1'b1) begin
        Bit#(32) v = truncate(req.wdata);
        if (a == 8'h0C && v[7:0] != 0) begin
          cmdP[1] <= True;
          cmdV[1] <= v[7:0];
        end
      end
      let rsp <- r.regs.access(req);
      return rsp;
    endmethod
  endinterface

  method Bool irq = (linkStR == 2'd2) && encDoneR && (r.ctrl[1] == 1'b1);
endmodule

endpackage
