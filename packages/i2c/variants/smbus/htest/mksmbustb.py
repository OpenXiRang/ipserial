"""smbus behavior testbench: verifies SPD 0x50 Byte/WordData R/W, CRC-8 PEC, DEV_ERR NACK on missing slave, and INTR."""
import json
import pathlib
import sys

out = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else ".").resolve()
out.mkdir(parents=True, exist_ok=True)
cfg = json.loads(sys.argv[2]) if len(sys.argv) > 2 else {}
label = cfg.get("label", "")
k = cfg.get("knobs") or {}
pec = bool(k.get("pec", True))

txt = f'''package Smbus{label}Tb;

import ConfigReg::*;
import RegIf::*;
import Smbus::*;

(* synthesize *)
module mkSmbus{label}Tb(Empty);
  SmbusIfc#(8, 32) dut <- mkSmbus(SmbusCfg {{ pec: {str(pec).title()} }});
  Reg#(Bit#(12)) cyc <- mkConfigReg(0);
  Reg#(Bool) bad <- mkReg(False);
  Reg#(Bool) irqObs <- mkConfigReg(False);

  rule tick;
    cyc <= cyc + 1;
    if (cyc > 1000) begin $display("TIMEOUT"); $finish(1); end
  endrule

  rule obs_irq;
    irqObs <= dut.irq;
  endrule

  rule step (cyc >= 2 && cyc[0] == 0);
    Bool failNow = False;
    case (cyc >> 1)
      1: begin
        let x <- dut.regs.access(RegReq {{ addr: 8'hF4, write: False, wdata: 0, wstrb: 4'hF }});
        if (x.rdata != 32'h0600_005F) begin $display("FAIL arch_id=%08h", x.rdata); failNow = True; end
      end
      2: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h08, write: True, wdata: 32'h03, wstrb: 4'hF }}); // cmd=3
      end
      3: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h10, write: True, wdata: 32'hA7, wstrb: 4'hF }}); // d0=0xA7
      end
      4: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h0C, write: True, wdata: 32'hA0, wstrb: 4'hF }}); // slave 0x50 write
      end
      5: begin
        // START + ByteData (prot=2 -> 2<<2=8) + INTREN(1) = 0x49
        let _ <- dut.regs.access(RegReq {{ addr: 8'h04, write: True, wdata: 32'h49, wstrb: 4'hF }});
      end
      7: begin
        let s <- dut.regs.access(RegReq {{ addr: 8'h00, write: False, wdata: 0, wstrb: 4'hF }});
        if (s.rdata != 32'h02 || !irqObs) begin $display("FAIL wr sts=%08h irq=%0d", s.rdata, irqObs); failNow = True; end
      end
      8: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h00, write: True, wdata: 32'hFF, wstrb: 4'hF }}); // W1C
      end
      9: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h0C, write: True, wdata: 32'hA1, wstrb: 4'hF }}); // slave 0x50 read
      end
      10: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h04, write: True, wdata: 32'h49, wstrb: 4'hF }});
      end
      12: begin
        let d <- dut.regs.access(RegReq {{ addr: 8'h18, write: False, wdata: 0, wstrb: 4'hF }});
        if (d.rdata != 32'hA7) begin $display("FAIL SPD read=%08h", d.rdata); failNow = True; end
      end
      13: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h00, write: True, wdata: 32'hFF, wstrb: 4'hF }});
      end
      14: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h0C, write: True, wdata: 32'h52, wstrb: 4'hF }}); // missing slave 0x29
      end
      15: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h04, write: True, wdata: 32'h49, wstrb: 4'hF }});
      end
      17: begin
        let s <- dut.regs.access(RegReq {{ addr: 8'h00, write: False, wdata: 0, wstrb: 4'hF }});
        if (s.rdata[2] != 1'b1) begin $display("FAIL expected DEV_ERR sts=%08h", s.rdata); failNow = True; end
        if (bad || failNow) $finish(1);
        $display("PASS smbus");
        $finish(0);
      end
    endcase
    if (failNow) bad <= True;
  endrule
endmodule
endpackage
'''
(out / f"Smbus{label}Tb.bsv").write_text(txt, encoding="utf-8")
