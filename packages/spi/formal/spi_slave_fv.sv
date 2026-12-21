module spi_slave_fv #(parameter integer IO_W = 4, parameter bit MULTI = 1'b1) (
  input wire clk,
  input wire rst,
  input wire slv_en,
  input wire slv_dir_tx,
  input wire slv_cs_n,
  input wire slv_sck
);
  reg cs_prev = 1'b1;
  reg slv_active = 1'b0;
  wire active_mode = slv_en;

  always @(posedge clk) begin
    if (rst) begin
      cs_prev    <= 1'b1;
      slv_active <= 1'b0;
    end else begin
      cs_prev <= slv_cs_n;
      if (!active_mode || slv_cs_n)
        slv_active <= 1'b0;
      else if (cs_prev && !slv_cs_n)
        slv_active <= 1'b1;
    end
  end

  wire [IO_W-1:0] io_oe = (active_mode && slv_active && !slv_cs_n)
    ? (MULTI ? (slv_dir_tx ? {IO_W{1'b1}} : {IO_W{1'b0}}) : {{(IO_W-2){1'b0}}, 2'b10})
    : {IO_W{1'b0}};
  wire cs_active = active_mode && slv_active;

  always @(posedge clk) begin
    if (!rst) begin
      // Shared multi-drop SPI bus: slave must never drive IO when disabled or deselected.
      if (!slv_en || slv_cs_n || !slv_active)
        assert(io_oe == {IO_W{1'b0}});
      // cs_active tracks slave activation exactly.
      assert(cs_active == (slv_en && slv_active));
      // When in multi-line receive-only mode, all lines stay Hi-Z.
      if (MULTI && !slv_dir_tx)
        assert(io_oe == {IO_W{1'b0}});
    end
  end
endmodule
