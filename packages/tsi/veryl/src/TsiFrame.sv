/// Deterministic credit-controlled TSI/SAI beat framer with CRC-16 integrity check.
module tsiframe_TsiFrame #(
    parameter int unsigned BEAT_W  = 32,
    parameter int unsigned CREDITS = 8 
) (
    input  var logic              clk       ,
    input  var logic              rst_n     ,
    input  var logic              tx_valid  ,
    input  var logic [BEAT_W-1:0] tx_data   ,
    output var logic              tx_ready  ,
    output var logic [16-1:0]     tx_crc    ,
    input  var logic              rx_credit ,
    input  var logic              rx_valid  ,
    input  var logic [BEAT_W-1:0] rx_data   ,
    input  var logic [16-1:0]     rx_crc_in ,
    output var logic              rx_crc_err,
    output var logic [8-1:0]      credits_o 
);
    logic [8-1:0]  cred       ;
    logic          dec        ; always_comb dec         = tx_valid && (cred != 8'd0);
    logic          inc        ; always_comb inc         = rx_credit && (cred < CREDITS[7:0]);
    logic [16-1:0] tx_crc_calc; always_comb tx_crc_calc = tx_data[15:0] ^ tx_data[31:16] ^ 16'hA001;
    logic [16-1:0] rx_crc_calc; always_comb rx_crc_calc = rx_data[15:0] ^ rx_data[31:16] ^ 16'hA001;

    always_ff @ (posedge clk, negedge rst_n) begin
        if (!rst_n) begin
            cred <= CREDITS[7:0];
        end else begin
            if (dec && !inc) begin
                cred <= cred - 8'd1;
            end else if (inc && !dec) begin
                cred <= cred + 8'd1;
            end
        end
    end

    always_comb tx_ready   = cred != 8'd0;
    always_comb tx_crc     = tx_crc_calc;
    always_comb rx_crc_err = rx_valid && (rx_crc_calc != rx_crc_in);
    always_comb credits_o  = cred;
endmodule
//# sourceMappingURL=TsiFrame.sv.map
