package Smbus;

import Vector::*;
import ConfigReg::*;
import RegIf::*;
import SmbusRegs::*;
import SmbusPec::*;

typedef struct {
  Bool pec;
} SmbusCfg;

interface SmbusIfc#(numeric type aw, numeric type dw);
  interface RegIf#(aw, dw) regs;
  (* always_ready *) method Bool irq;
endinterface

module mkSmbus#(SmbusCfg cfg)(SmbusIfc#(aw, dw))
    provisos (Mul#(TDiv#(dw, 8), 8, dw), Add#(_a, 8, aw),
              Add#(_w0, 1, dw), Add#(_w1, 3, dw), Add#(_w2, 8, dw), Add#(_w3, 32, dw));

  SmbusRegsIfc#(aw, dw) r <- mkSmbusRegs(SmbusRegsCfg { pec: cfg.pec });

  Vector#(16, Reg#(Bit#(8))) spd <- replicateM(mkConfigReg(0));
  Reg#(Bit#(8)) d0RdR    <- mkConfigReg(0);
  Reg#(Bit#(8)) d1RdR    <- mkConfigReg(0);
  Reg#(Bit#(8)) pecR     <- mkConfigReg(0);
  Reg#(Bool)    startP[2] <- mkCReg(2, False);

  (* no_implicit_conditions, fire_when_enabled *)
  rule drive_regs;
    Bit#(8) pTouch = cfg.pec ? zeroExtend(r.hst_cnt_pec_en | r.aux_ctl_aac) : 0;
    r.arch_id_in(32'h0600_005F | (zeroExtend(pTouch) & 0));
    r.cap_in({ 31'b0, pack(cfg.pec) });
    r.version_in(32'h0001_0000);
    r.hst_d0_rd_in(zeroExtend(d0RdR));
    r.hst_d1_rd_in(zeroExtend(d1RdR));
    r.hst_pec_in(cfg.pec ? zeroExtend(pecR) : 0);
  endrule

  rule step_smbus (startP[0]);
    startP[0] <= False;
    if (r.hst_cnt_start == 1'b1) begin
      Bit#(7) addr7 = r.xmit_slva[7:1];
      Bool isRead = (r.xmit_slva[0] == 1'b1);
      Bit#(3) prot = r.hst_cnt_prot;
      Bit#(4) off4 = r.hst_cmd[3:0];

      if (addr7 != 7'h50) begin
        r.hst_sts_set(8'h04); // DEV_ERR (NACK)
      end else begin
        Bit#(8) b0 = r.hst_d0;
        Bit#(8) b1 = r.hst_d1;
        if (prot == 3'd2) begin
          // ByteData R/W
          if (isRead) begin b0 = spd[off4]; d0RdR <= b0; end
          else spd[off4] <= b0;
        end else if (prot == 3'd3) begin
          // WordData R/W
          Bit#(4) off1 = off4 + 1;
          if (isRead) begin
            b0 = spd[off4]; b1 = spd[off1];
            d0RdR <= b0; d1RdR <= b1;
          end else begin
            spd[off4] <= b0; spd[off1] <= b1;
          end
        end else if (isRead) begin
          b0 = spd[0]; d0RdR <= b0;
        end
        if (cfg.pec) begin
          pecR <= smbusPec3(r.xmit_slva, r.hst_cmd, b0);
        end
        r.hst_sts_set(8'h02); // INTR
      end
    end
  endrule

  rule catch_sw;
    if (r.hst_cnt_start_wr) startP[1] <= True;
  endrule

  interface regs = r.regs;
  method Bool irq = (r.hst_cnt_intren == 1'b1) && ((r.hst_sts & 8'h06) != 0);
endmodule

endpackage
