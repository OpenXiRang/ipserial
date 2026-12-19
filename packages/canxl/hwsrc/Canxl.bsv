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
endpackage
