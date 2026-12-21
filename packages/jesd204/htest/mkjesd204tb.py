"""JESD204B behavioral testbench: K28.5 CGS->ILA->DATA handshake and scrambler."""
import json
import pathlib
import sys

out = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else ".").resolve()
out.mkdir(parents=True, exist_ok=True)
cfg = json.loads(sys.argv[2]) if len(sys.argv) > 2 else {}
label = cfg.get("label", "")
k = cfg.get("knobs") or {}
ln = int(k.get("lanes", 4))
sc = bool(k.get("scramble", True))
rx_en = bool(k.get("rx", False))

rx_checks = f"""      15: begin
        let fr <- dut.regs.access(RegReq {{ addr: 8'h10, write: False, wdata: 0, wstrb: 4'hF }});
        let _ <- dut.regs.access(RegReq {{ addr: 8'h04, write: True, wdata: fr.rdata, wstrb: 4'hF }});
      end
      16: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h0C, write: True, wdata: 32'h4, wstrb: 4'hF }}); // descramble
      end
      19: begin
        let rs <- dut.regs.access(RegReq {{ addr: 8'h18, write: False, wdata: 0, wstrb: 4'hF }});
        if (rs.rdata != 32'hA55A) begin
          $display("FAIL jesd rx_sample=%08h want 0000A55A", rs.rdata); failNow = True;
        end
      end
      default: if (step >= 21) begin""" if rx_en else """      default: if (step >= 16) begin"""

(out / f"Jesd204{label}Tb.bsv").write_text(f'''package Jesd204{label}Tb;

import ConfigReg::*;
import RegIf::*;
import Jesd204::*;

(* synthesize *)
module mkJesd204{label}Tb(Empty);
  Jesd204Ifc#(8, 32, {ln}) dut <- mkJesd204(Jesd204Cfg {{ scramble: {str(sc).title()}, rx: {str(rx_en).title()} }});
  Reg#(Bit#(8)) step <- mkConfigReg(0);
  Reg#(Bool) bad <- mkConfigReg(False);
  Reg#(Bool) irqObs <- mkConfigReg(False);
  Reg#(Bit#(16)) wdCyc <- mkConfigReg(0);

  rule watchdog;
    wdCyc <= wdCyc + 1;
    if (wdCyc > 500) begin $display("FAIL TIMEOUT Jesd204Tb"); $finish(1); end
  endrule

  rule obs_irq;
    irqObs <= dut.irq;
  endrule

  rule run;
    Bool failNow = False;
    case (step)
      0: noAction;
      1: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h00, write: True, wdata: 32'h3, wstrb: 4'hF }});
      end
      2: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h08, write: True, wdata: 32'h1BC, wstrb: 4'hF }}); // K28.5
      end
      3: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h0C, write: True, wdata: 32'h1, wstrb: 4'hF }});
      end
      6: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h08, write: True, wdata: 32'h17C, wstrb: 4'hF }}); // K28.3 ILA end
      end
      7: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h0C, write: True, wdata: 32'h1, wstrb: 4'hF }});
      end
      10: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h04, write: True, wdata: 32'hA55A, wstrb: 4'hF }});
      end
      11: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h0C, write: True, wdata: 32'h2, wstrb: 4'hF }}); // scramble
      end
      14: begin
        let st <- dut.regs.access(RegReq {{ addr: 8'h14, write: False, wdata: 0, wstrb: 4'hF }});
        let fr <- dut.regs.access(RegReq {{ addr: 8'h10, write: False, wdata: 0, wstrb: 4'hF }});
        Bool expMatch = ({str(sc).title()}) ? (fr.rdata != 32'hA55A) : (fr.rdata == 32'hA55A);
        if (!irqObs || st.rdata[2] != 1'b1 || !expMatch) begin
          $display("FAIL jesd st=%08h fr=%08h irq=%b", st.rdata, fr.rdata, irqObs); failNow = True;
        end
      end
{rx_checks}
        if (bad || failNow) $finish(1);
        else begin $display("PASS Jesd204Tb"); $finish(0); end
      end
    endcase
    if (failNow) bad <= True;
    step <= step + 1;
  endrule
endmodule

endpackage
''', encoding="utf-8", newline="\n")
