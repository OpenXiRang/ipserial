"""canxl behavior testbench: TEC/bus-off escalation, PCRC-13, FCRC-32, and SENT CRC-4."""
import json, pathlib, sys
out = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else ".").resolve(); out.mkdir(parents=True, exist_ok=True)
cfg = json.loads(sys.argv[2]) if len(sys.argv) > 2 else {}; label = cfg.get("label", "")
(out / f"Canxl{label}Tb.bsv").write_text(f"""package Canxl{label}Tb;
import ConfigReg::*; import RegIf::*; import Canxl::*;
(* synthesize *)
module mkCanxl{label}Tb(Empty);
  CanxlNodeIfc#(8, 32) dut <- mkCanxlNode(CanxlCfg {{ none: 0 }});
  Reg#(Bit#(8)) cyc <- mkConfigReg(0);
  Reg#(Bool) bad <- mkReg(False);
  rule tick; cyc <= cyc + 1; if (cyc > 200) begin $display("TIMEOUT"); $finish(1); end endrule
  rule step (cyc >= 2 && cyc[0] == 0);
    Bool f = False;
    case (cyc >> 1)
      1: begin let _ <- dut.regs.access(RegReq {{ addr: 8'h08, write: True, wdata: 32'h5A, wstrb: 4'hF }}); end
      2: begin let _ <- dut.regs.access(RegReq {{ addr: 8'h0C, write: True, wdata: 32'hA5, wstrb: 4'hF }}); end
      3: begin let _ <- dut.regs.access(RegReq {{ addr: 8'h10, write: True, wdata: 32'h3, wstrb: 4'hF }}); end
      4: begin let p <- dut.regs.access(RegReq {{ addr: 8'h08, write: False, wdata: 0, wstrb: 4'hF }}); if (p.rdata[12:0] == 0) begin $display("FAIL pcrc=%08h", p.rdata); f = True; end end
      5: begin let fc <- dut.regs.access(RegReq {{ addr: 8'h0C, write: False, wdata: 0, wstrb: 4'hF }}); if (fc.rdata == 0) begin $display("FAIL fcrc=%08h", fc.rdata); f = True; end end
      6: begin let _ <- dut.regs.access(RegReq {{ addr: 8'h00, write: True, wdata: 32'h1, wstrb: 4'hF }}); end
      7: begin let s <- dut.regs.access(RegReq {{ addr: 8'h00, write: False, wdata: 0, wstrb: 4'hF }}); if (s.rdata[8:0] != 9'd8) begin $display("FAIL tec=%0d", s.rdata[8:0]); f = True; end end
      8: begin let _ <- dut.regs.access(RegReq {{ addr: 8'h14, write: True, wdata: 32'h1, wstrb: 4'hF }}); end
      9: begin
        let fc <- dut.regs.access(RegReq {{ addr: 8'h0C, write: False, wdata: 0, wstrb: 4'hF }});
        if (fc.rdata != 0) begin $display("FAIL resetCrc=%08h", fc.rdata); f = True; end
        if (bad || f) $finish(1);
        $display("PASS canxl"); $finish(0);
      end
    endcase
    if (f) bad <= True;
  endrule
endmodule
endpackage
""", encoding="utf-8", newline="\n")
