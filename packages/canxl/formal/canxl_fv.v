module canxl_fv(input wire clk, input wire rst_n, input wire err_p, input wire ok_p);
  localparam [1:0] ACT=0, PAS=1, OFF=2;
  reg [8:0] tec;
  reg [1:0] st;
  always @(posedge clk) begin
    if (!rst_n) begin tec <= 0; st <= ACT; end
    else if (st != OFF) begin
      if (err_p) begin
        if (tec >= 9'd248) begin tec <= 9'd256; st <= OFF; end
        else begin tec <= tec + 9'd8; if (tec + 9'd8 >= 9'd128) st <= PAS; end
      end else if (ok_p && tec > 0) begin
        tec <= tec - 9'd1;
        if (tec - 9'd1 < 9'd128) st <= ACT;
      end
    end
  end
`ifdef FORMAL
  reg f_init = 0;
  always @(*) begin if (!f_init) assume(!rst_n); else assume(rst_n); end
  always @(posedge clk) begin
    f_init <= 1;
    if (f_init && rst_n) begin
      assert(!(st == OFF) || (tec == 9'd256));
      assert(!(st == ACT) || (tec < 9'd128));
    end
  end
`endif
endmodule
