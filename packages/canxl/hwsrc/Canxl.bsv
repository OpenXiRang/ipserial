package Canxl;

typedef enum { CanActive = 0, CanPassive = 1, CanBusOff = 2 } CanErrSt deriving (Bits, Eq, FShow);

interface CanxlIfc;
  method Action   onFrameErr(Bool errPulse, Bool okPulse);
  method Bit#(9)  tec;
  method CanErrSt errState;
endinterface

module mkCanxl(CanxlIfc);
  Reg#(Bit#(9))  tecR <- mkReg(0);
  Reg#(CanErrSt) stR  <- mkReg(CanActive);

  method Action onFrameErr(Bool errPulse, Bool okPulse);
    if (stR != CanBusOff) begin
      if (errPulse) begin
        Bit#(9) nt = (tecR >= 9'd248) ? 9'd256 : (tecR + 9'd8);
        tecR <= nt;
        if (nt >= 9'd256)      stR <= CanBusOff;
        else if (nt >= 9'd128) stR <= CanPassive;
      end else if (okPulse && tecR > 0) begin
        Bit#(9) nt = tecR - 9'd1;
        tecR <= nt;
        if (nt < 9'd128) stR <= CanActive;
      end
    end
  endmethod
  method Bit#(9)  tec      = tecR;
  method CanErrSt errState = stR;
endmodule
import RegIf::*;

typedef struct { Bit#(0) none; } CanxlCfg;

interface CanxlNodeIfc#(numeric type aw, numeric type dw);
  interface RegIf#(aw, dw) regs;
endinterface

module mkCanxlNode#(CanxlCfg cfg)(CanxlNodeIfc#(aw, dw))
    provisos (Add#(a__, 8, aw), Add#(b__, 32, dw));
  CanxlIfc core <- mkCanxl;
  interface RegIf regs;
    method ActionValue#(RegRsp#(dw)) access(RegReq#(aw, dw) r);
      Bit#(8) off = truncate(r.addr);
      Bit#(32) wd = truncate(r.wdata);
      Bit#(32) rd = 0;
      Bool err = False;
      if (r.write) begin
        if (off == 8'h00) core.onFrameErr(wd[0] == 1, wd[1] == 1);
        else err = True;
      end else begin
        if (off == 8'h00) rd = {21'd0, pack(core.errState), core.tec};
        else err = True;
      end
      return RegRsp { rdata: zeroExtend(rd), err: err };
    endmethod
  endinterface
endmodule
endpackage

