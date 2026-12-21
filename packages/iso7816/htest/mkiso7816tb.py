"""ISO7816 behavioral testbench: ATR 0x3B emission, even parity, T=0/T=1 LRC loopback."""
import json
import pathlib
import sys

out = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else ".").resolve()
out.mkdir(parents=True, exist_ok=True)
cfg = json.loads(sys.argv[2]) if len(sys.argv) > 2 else {}
label = cfg.get("label", "")
k = cfg.get("knobs") or {}
fd = int(k.get("fifoDepth", 16))
t1 = bool(k.get("t1", True))
card = bool(k.get("card", False))

card_checks = f"""      10: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h1C, write: True, wdata: 32'h1, wstrb: 4'hF }}); // card_en=1
      end
      11: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h0C, write: True, wdata: 32'h1, wstrb: 4'hF }}); // reset APDU idx
      end
      12: begin let _ <- dut.regs.access(RegReq {{ addr: 8'h08, write: True, wdata: 32'h00, wstrb: 4'hF }}); end // CLA
      14: begin let _ <- dut.regs.access(RegReq {{ addr: 8'h08, write: True, wdata: 32'hA4, wstrb: 4'hF }}); end // INS
      16: begin let _ <- dut.regs.access(RegReq {{ addr: 8'h08, write: True, wdata: 32'h04, wstrb: 4'hF }}); end // P1
      18: begin let _ <- dut.regs.access(RegReq {{ addr: 8'h08, write: True, wdata: 32'h00, wstrb: 4'hF }}); end // P2
      20: begin
        let cr <- dut.regs.access(RegReq {{ addr: 8'h20, write: False, wdata: 0, wstrb: 4'hF }});
        if (cr.rdata[15:0] != 16'h9000 || cr.rdata[23:16] != 8'hA4 || cr.rdata[31:24] != 8'd1) begin
          $display("FAIL card_rsp=%08h", cr.rdata); failNow = True;
        end
      end
      default: if (step >= 22) begin""" if card else """      default: if (step >= 11) begin"""

(out / f"Iso7816{label}Tb.bsv").write_text(f'''package Iso7816{label}Tb;

import ConfigReg::*;
import RegIf::*;
import Iso7816::*;

(* synthesize *)
module mkIso7816{label}Tb(Empty);
  Iso7816Ifc#(8, 32, {fd}) dut <- mkIso7816(Iso7816Cfg {{ t1: {str(t1).title()}, card: {str(card).title()} }});
  Reg#(Bit#(8)) step <- mkConfigReg(0);
  Reg#(Bool) bad <- mkReg(False);
  Reg#(Bool) irqObs <- mkConfigReg(False);

  rule obs_irq;
    irqObs <= dut.irq;
  endrule

  rule run;
    Bool failNow = False;
    case (step)
      0: noAction;
      1: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h00, write: True, wdata: 32'hF, wstrb: 4'hF }});
      end
      2: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h0C, write: True, wdata: 32'h1, wstrb: 4'hF }}); // cold ATR
      end
      5: begin
        let rb <- dut.regs.access(RegReq {{ addr: 8'h10, write: False, wdata: 0, wstrb: 4'hF }});
        if (!irqObs || rb.rdata[7:0] != 8'h3B) begin $display("FAIL atr=%02x irq=%b", rb.rdata, irqObs); failNow = True; end
      end
      6: begin
        let _ <- dut.regs.access(RegReq {{ addr: 8'h08, write: True, wdata: 32'hA4, wstrb: 4'hF }});
      end
      9: begin
        let rb <- dut.regs.access(RegReq {{ addr: 8'h10, write: False, wdata: 0, wstrb: 4'hF }});
        let lrc <- dut.regs.access(RegReq {{ addr: 8'h14, write: False, wdata: 0, wstrb: 4'hF }});
        if (rb.rdata[7:0] != 8'hA4 || ({str(t1).title()} && lrc.rdata != 32'hA4)) begin
          $display("FAIL tx=%02x lrc=%02x", rb.rdata, lrc.rdata);
          failNow = True;
        end
      end
{card_checks}
        if (bad || failNow) $finish(1);
        else begin $display("PASS Iso7816Tb"); $finish(0); end
      end
    endcase
    if (failNow) bad <= True;
    step <= step + 1;
  endrule
endmodule

endpackage
''', encoding="utf-8")
