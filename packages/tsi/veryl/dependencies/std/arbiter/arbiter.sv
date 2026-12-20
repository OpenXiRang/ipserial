/// Arbiter
///
/// Grants one of the requests by the arbitration scheme specified by `KIND`.
///
/// * `KIND == ROUND_ROBIN`   : Uses `round_robin_arbiter`
/// * `KIND == FIXED_PRIORITY`: Uses `fixed_priority_arbiter`
///
/// When `KEEP_RESULT` is enabled, the grant is kept until it is released by `i_free`.
/// New requests are not arbitrated while the grant is kept.
module __std_arbiter
    import __std_arbiter_pkg::*;
    import __std_utils::clog2_clipped;
#(
    parameter  int unsigned                                     REQUESTS        = 2                                            ,
    parameter  arbiter_kind                                     KIND            = __std_arbiter_pkg::arbiter_kind_ROUND_ROBIN  ,
    parameter  bit                                              ONEHOT_GRANT    = 1'b1                                         ,
    parameter  bit                                              KEEP_RESULT     = 1'b1                                         ,
    parameter  int unsigned                                     GRANT_WIDTH     = calc_grant_width(
        REQUESTS,
        ONEHOT_GRANT
    )     ,
    parameter  int unsigned                                     FREE_WIDTH      = REQUESTS                                     ,
    parameter  bit                                              PRIORITY_ENABLE = 1'b0                                         ,
    parameter  int unsigned                                     PRIORITY_WIDTH  = 1                                            ,
    parameter  bit                                              FIXED_PRIORITY  = 1'b0                                         ,
    parameter  bit           [REQUESTS-1:0][PRIORITY_WIDTH-1:0] PRIORITY        = '0                                           ,
    parameter  bit                                              WEIGHT_ENABLE   = 1'b0                                         ,
    parameter  int unsigned                                     WEIGHT_WIDTH    = 1                                            ,
    parameter  bit           [REQUESTS-1:0][WEIGHT_WIDTH-1:0]   INITIAL_WEIGHT  = '1                                           ,
    parameter  selector_kind                                    SELECTOR_KIND   = __std_arbiter_pkg::selector_kind_LZC         ,
    localparam int unsigned                                     STATE_WIDTH     = clog2_clipped(
        REQUESTS,
        1
    )                   ,
    localparam int unsigned                                     N_SLOTS         = calc_n_slots(
        PRIORITY_ENABLE,
        PRIORITY_WIDTH
    )
) (
    input  var logic                                    i_clk          , /// Clock
    input  var logic                                    i_rst          , /// Reset
    input  var logic                                    i_init         , /// Initialize the round robin state and weights (`ROUND_ROBIN` only)
    input  var logic [REQUESTS-1:0][PRIORITY_WIDTH-1:0] i_priority     , /// Priority of each request (used when `PRIORITY_ENABLE` and `!FIXED_PRIORITY`)
    input  var logic                                    i_weight_valid , /// Use `i_weight` as the weights for the next round (`ROUND_ROBIN` only)
    input  var logic [REQUESTS-1:0][WEIGHT_WIDTH-1:0]   i_weight       , /// Weight of each request (`ROUND_ROBIN` only)
    input  var logic [REQUESTS-1:0]                     i_request      , /// Requests
    output var logic [GRANT_WIDTH-1:0]                  o_grant        , /// Grant (onehot or binary index)
    input  var logic [FREE_WIDTH-1:0]                   i_free         , /// Release the kept grant (used when `KEEP_RESULT`)
    input  var logic                                    i_update_state , /// Update the arbiter state by the current grant
    output var logic [N_SLOTS-1:0][STATE_WIDTH-1:0]     o_current_state /// Current round robin state (`ROUND_ROBIN` only)
);



    if (REQUESTS >= 2) begin :g
        logic [REQUESTS-1:0]    request;
        logic [GRANT_WIDTH-1:0] grant  ;
        logic                   busy   ;

        always_comb begin
            request = ((!busy) ? ( i_request ) : ( '0 ));
        end

        if (KIND == __std_arbiter_pkg::arbiter_kind_ROUND_ROBIN) begin :g_arbiter
            __std_round_robin_arbiter #(
                .REQUESTS        (REQUESTS       ),
                .ONEHOT_GRANT    (ONEHOT_GRANT   ),
                .PRIORITY_ENABLE (PRIORITY_ENABLE),
                .PRIORITY_WIDTH  (PRIORITY_WIDTH ),
                .FIXED_PRIORITY  (FIXED_PRIORITY ),
                .PRIORITY        (PRIORITY       ),
                .WEIGHT_ENABLE   (WEIGHT_ENABLE  ),
                .WEIGHT_WIDTH    (WEIGHT_WIDTH   ),
                .INITIAL_WEIGHT  (INITIAL_WEIGHT ),
                .SELECTOR_KIND   (SELECTOR_KIND  )
            ) u_arbiter (
                .i_clk           (i_clk          ),
                .i_rst           (i_rst          ),
                .i_init          (i_init         ),
                .i_priority      (i_priority     ),
                .i_weight_valid  (i_weight_valid ),
                .i_weight        (i_weight       ),
                .i_request       (request        ),
                .o_grant         (grant          ),
                .i_update_state  (i_update_state ),
                .o_current_state (o_current_state)
            );
        end else begin :g_arbiter
            __std_fixed_priority_arbiter #(
                .REQUESTS        (REQUESTS       ),
                .ONEHOT_GRANT    (ONEHOT_GRANT   ),
                .PRIORITY_ENABLE (PRIORITY_ENABLE),
                .PRIORITY_WIDTH  (PRIORITY_WIDTH ),
                .FIXED_PRIORITY  (FIXED_PRIORITY ),
                .PRIORITY        (PRIORITY       ),
                .SELECTOR_KIND   (SELECTOR_KIND  )
            ) u_arbiter (
                .i_priority (i_priority),
                .i_request  (request   ),
                .o_grant    (grant     )
            );

            always_comb begin
                o_current_state = '0;
            end
        end

        if (KEEP_RESULT) begin :g_grant
            logic                   free         ;
            logic                   update       ;
            logic [GRANT_WIDTH-1:0] current_grant;
            logic [GRANT_WIDTH-1:0] grant_latched;

            always_comb begin
                o_grant = current_grant;
            end

            always_comb begin
                if (!busy) begin
                    current_grant = grant;
                end else begin
                    current_grant = grant_latched;
                end
            end

            always_comb begin
                update = i_update_state && (request != '0);
            end

            always_ff @ (posedge i_clk, negedge i_rst) begin
                if (!i_rst) begin
                    busy <= 1'b0;
                end else if (free) begin
                    busy <= 1'b0;
                end else if (update) begin
                    busy <= 1'b1;
                end
            end

            always_ff @ (posedge i_clk, negedge i_rst) begin
                if (!i_rst) begin
                    grant_latched <= GRANT_WIDTH'(0);
                end else if (update) begin
                    grant_latched <= grant;
                end
            end

            if (FREE_WIDTH == 1) begin :g_free
                always_comb begin
                    free = i_free;
                end
            end else if (ONEHOT_GRANT) begin :g_free
                always_comb begin
                    free = (i_free & current_grant) != '0;
                end
            end else begin :g_free
                always_comb begin
                    free = i_free[current_grant];
                end
            end
        end else begin :g_grant
            always_comb begin
                o_grant = grant;
            end

            always_comb begin
                busy = 1'b0;
            end
        end
    end else if (ONEHOT_GRANT) begin :g
        always_comb begin
            o_grant         = '1;
            o_current_state = '0;
        end
    end else begin :g
        always_comb begin
            o_grant         = GRANT_WIDTH'(0);
            o_current_state = '0;
        end
    end
endmodule
//# sourceMappingURL=arbiter.sv.map
