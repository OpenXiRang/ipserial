package Canxl;

import RegIf::*;

typedef enum { CanActive = 0, CanPassive = 1, CanBusOff = 2 } CanErrSt deriving (Bits, Eq, FShow);

// ISO 11898-1:2024 13-bit Preface CRC (poly 0x1949) byte step.
function Bit#(13) canxlPcrcStep(Bit#(13) crc, Bit#(8) b);
  Bit#(13) c = crc;
  for (Integer i = 7; i >= 0; i = i - 1) begin
    Bit#(1) fb = c[12] ^ b[i];
    c = (fb == 1'b1) ? ((c << 1) ^ 13'h1949) : (c << 1);
  end
  return c;
endfunction

// ISO 11898-1:2024 32-bit Frame CRC (poly 0x1F5624F5) byte step.
function Bit#(32) canxlFcrcStep(Bit#(32) crc, Bit#(8) b);
  Bit#(32) c = crc;
  for (Integer i = 7; i >= 0; i = i - 1) begin
    Bit#(1) fb = c[31] ^ b[i];
    c = (fb == 1'b1) ? ((c << 1) ^ 32'h1F5624F5) : (c << 1);
  end
  return c;
endfunction

// SAE J2716 SENT CRC-4 (poly x^4+x^3+x^2+1 = 0x1D, seed 5) nibble step.
function Bit#(4) sentCrc4Step(Bit#(4) crc, Bit#(4) nib);
  Bit#(4) c = crc;
  for (Integer i = 3; i >= 0; i = i - 1) begin
    Bit#(1) fb = c[3] ^ nib[i];
    c = (fb == 1'b1) ? ((c << 1) ^ 4'hD) : (c << 1);
  end
  return c;
endfunction

interface CanxlIfc;
  method Action   onFrameErr(Bool errPulse, Bool okPulse);
  method Bit#(9)  tec;
  method CanErrSt errState;
endinterface

interface CanxlFullIfc;
  method Action   onFrameErr(Bool errPulse, Bool okPulse);
  method Action   onRxErr(Bool errPulse, Bool okPulse);
  method Action   pushPcrcByte(Bit#(8) b);
  method Action   pushFcrcByte(Bit#(8) b);
  method Action   pushSentNibble(Bit#(4) nib);
  method Action   resetCrc;
  method Bit#(9)  tec;
  method Bit#(9)  rec;
  method CanErrSt errState;
  method Bit#(13) pcrc;
  method Bit#(32) fcrc;
  method Bit#(4)  sentCrc;
  method Bit#(12) payloadLen;
endinterface

module mkCanxlFull(CanxlFullIfc);
  Reg#(Bit#(9))  tecR  <- mkReg(0);
  Reg#(Bit#(9))  recR  <- mkReg(0);
  Reg#(CanErrSt) stR   <- mkReg(CanActive);
  Reg#(Bit#(13)) pcrcR <- mkReg(0);
  Reg#(Bit#(32)) fcrcR <- mkReg(0);
  Reg#(Bit#(4))  sentR <- mkReg(4'd5);
  Reg#(Bit#(12)) payR  <- mkReg(0);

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
        if (nt < 9'd128 && recR < 9'd128) stR <= CanActive;
      end
    end
  endmethod

  method Action onRxErr(Bool errPulse, Bool okPulse);
    if (stR != CanBusOff) begin
      if (errPulse) begin
        Bit#(9) nr = (recR >= 9'd128) ? 9'd128 : (recR + 9'd1);
        recR <= nr;
        if (nr >= 9'd128 && stR == CanActive) stR <= CanPassive;
      end else if (okPulse && recR > 0) begin
        Bit#(9) nr = recR - 9'd1;
        recR <= nr;
        if (nr < 9'd128 && tecR < 9'd128) stR <= CanActive;
      end
    end
  endmethod

  method Action pushPcrcByte(Bit#(8) b);
    pcrcR <= canxlPcrcStep(pcrcR, b);
  endmethod

  method Action pushFcrcByte(Bit#(8) b);
    if (payR < 12'd2048) begin
      fcrcR <= canxlFcrcStep(fcrcR, b);
      payR  <= payR + 12'd1;
    end
  endmethod

  method Action pushSentNibble(Bit#(4) nib);
    sentR <= sentCrc4Step(sentR, nib);
  endmethod

  method Action resetCrc;
    pcrcR <= 0; fcrcR <= 0; sentR <= 4'd5; payR <= 0;
  endmethod

  method Bit#(9)  tec        = tecR;
  method Bit#(9)  rec        = recR;
  method CanErrSt errState   = stR;
  method Bit#(13) pcrc       = pcrcR;
  method Bit#(32) fcrc       = fcrcR;
  method Bit#(4)  sentCrc    = sentR;
  method Bit#(12) payloadLen = payR;
endmodule

module mkCanxl(CanxlIfc);
  CanxlFullIfc core <- mkCanxlFull;
  method Action   onFrameErr(Bool errPulse, Bool okPulse) = core.onFrameErr(errPulse, okPulse);
  method Bit#(9)  tec      = core.tec;
  method CanErrSt errState = core.errState;
endmodule

typedef struct { Bit#(0) none; } CanxlCfg;

interface CanxlNodeIfc#(numeric type aw, numeric type dw);
  interface RegIf#(aw, dw) regs;
endinterface

module mkCanxlNode#(CanxlCfg cfg)(CanxlNodeIfc#(aw, dw))
    provisos (Add#(a__, 8, aw), Add#(b__, 32, dw));
  CanxlFullIfc core <- mkCanxlFull;
  interface RegIf regs;
    method ActionValue#(RegRsp#(dw)) access(RegReq#(aw, dw) r);
      Bit#(8) off = truncate(r.addr);
      Bit#(32) wd = truncate(r.wdata);
      Bit#(32) rd = 0;
      Bool err = False;
      if (r.write) begin
        case (off)
          8'h00: core.onFrameErr(wd[0] == 1, wd[1] == 1);
          8'h04: core.onRxErr(wd[0] == 1, wd[1] == 1);
          8'h08: core.pushPcrcByte(wd[7:0]);
          8'h0c: core.pushFcrcByte(wd[7:0]);
          8'h10: core.pushSentNibble(wd[3:0]);
          8'h14: core.resetCrc;
          default: err = True;
        endcase
      end else begin
        case (off)
          8'h00: rd = {12'd0, core.rec, pack(core.errState), core.tec};
          8'h08: rd = {3'd0, core.payloadLen, core.sentCrc, core.pcrc};
          8'h0c: rd = core.fcrc;
          default: err = True;
        endcase
      end
      return RegRsp { rdata: zeroExtend(rd), err: err };
    endmethod
  endinterface
endmodule

endpackage
