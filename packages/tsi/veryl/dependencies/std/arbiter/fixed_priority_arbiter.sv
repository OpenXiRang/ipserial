/// Fixed priority arbiter
///
/// Grants the request with the lowest index.
///
/// * `PRIORITY_ENABLE`: Requests are classified by their priority and the request with the highest priority is granted.
///                      Among requests with the same priority, the request with the lowest index is granted.
module __std_fixed_priority_arbiter
    import __std_arbiter_pkg::*;
    import __std_utils::clog2_clipped;
#(
    parameter  int unsigned                                     REQUESTS        = 4                                       ,
    parameter  bit                                              ONEHOT_GRANT    = 1'b1                                    ,
    parameter  int unsigned                                     GRANT_WIDTH     = calc_grant_width(
        REQUESTS,
        ONEHOT_GRANT
    ),
    parameter  bit                                              PRIORITY_ENABLE = 1'b0                                    ,
    parameter  int unsigned                                     PRIORITY_WIDTH  = 1                                       ,
    parameter  bit                                              FIXED_PRIORITY  = 1'b0                                    ,
    parameter  bit           [REQUESTS-1:0][PRIORITY_WIDTH-1:0] PRIORITY        = '0                                      ,
    parameter  selector_kind                                    SELECTOR_KIND   = __std_arbiter_pkg::selector_kind_LZC    ,
    localparam int unsigned                                     INDEX_WIDTH     = clog2_clipped(
        REQUESTS,
        1
    )          
) (
    input  var logic [REQUESTS-1:0][PRIORITY_WIDTH-1:0] i_priority, /// Priority of each request (used when `PRIORITY_ENABLE` and `!FIXED_PRIORITY`)
    input  var logic [REQUESTS-1:0]                     i_request , /// Requests
    output var logic [GRANT_WIDTH-1:0]                  o_grant    /// Grant (onehot or binary index)
);



    localparam int unsigned COMPARE_WIDTH = 1 + (((PRIORITY_ENABLE) ? ( PRIORITY_WIDTH ) : ( 0 )));
    localparam int unsigned REQUEST_LSB   = COMPARE_WIDTH - 1;

    logic [REQUESTS-1:0]    grant_location;
    logic [INDEX_WIDTH-1:0] grant_index   ;

    always_comb begin
        if (ONEHOT_GRANT) begin
            o_grant = GRANT_WIDTH'(grant_location);
        end else begin
            o_grant = GRANT_WIDTH'(grant_index);
        end
    end

    if (PRIORITY_ENABLE || SELECTOR_KIND == __std_arbiter_pkg::selector_kind_FIND_MAX
        || (SELECTOR_KIND == __std_arbiter_pkg::selector_kind_LZC && REQUESTS > 64)) begin :g_arbiter

        logic [REQUESTS-1:0][COMPARE_WIDTH-1:0] compare_value;
        logic [REQUESTS-1:0]                    location     ;
        logic [COMPARE_WIDTH-1:0]               max_value    ;

        always_comb begin
            for (int i = 0; i < REQUESTS; i++) begin
                compare_value[i]              = '0;
                compare_value[i][REQUEST_LSB] = i_request[i];
                if (PRIORITY_ENABLE) begin
                    if (FIXED_PRIORITY) begin
                        compare_value[i][0+:PRIORITY_WIDTH] = PRIORITY[i];
                    end else begin
                        compare_value[i][0+:PRIORITY_WIDTH] = i_priority[i];
                    end
                end
            end
        end

        // The comparator tree selects an entry even if there is no request
        always_comb begin
            __std___arbiter_find_max__REQUESTS__COMPARE_WIDTH(compare_value, location, grant_index, max_value);
            grant_location = location & i_request;
        end
    end else if (SELECTOR_KIND == __std_arbiter_pkg::selector_kind_LOWEST_BIT) begin :g_arbiter
        localparam bit [INDEX_WIDTH-1:0][REQUESTS-1:0] INDEX_MASK = init_index_mask();

        always_comb begin
            grant_location = i_request & (~i_request + (REQUESTS'(1)));
            for (int i = 0; i < INDEX_WIDTH; i++) begin
                grant_index[i] = (grant_location & INDEX_MASK[i]) != '0;
            end
        end
    end else begin :g_arbiter
        localparam int unsigned COUNT_WIDTH = __std_lzc_common_pkg::result_width(REQUESTS);

        logic [COUNT_WIDTH-1:0] lzc_count;

        always_comb begin
            lzc_count = __std___lzc__REQUESTS(i_request, 1'b0);
            if (!lzc_count[($size(lzc_count, 1) - 1)]) begin
                grant_index    = INDEX_WIDTH'(lzc_count);
                grant_location = (REQUESTS'(1)) << grant_index;
            end else begin
                grant_index    = '0;
                grant_location = '0;
            end
        end
    end

    function automatic bit [INDEX_WIDTH-1:0][REQUESTS-1:0] init_index_mask() ;
        bit [INDEX_WIDTH-1:0][REQUESTS-1:0] mask;

        for (int i = 0; i < INDEX_WIDTH; i++) begin
            for (int j = 0; j < REQUESTS; j++) begin
                mask[i][j] = ((j >> i) % 2) == 1;
            end
        end

        return mask;
    endfunction

    function automatic void __std___arbiter_find_max__REQUESTS__COMPARE_WIDTH(
        input  var logic [REQUESTS-1:0][COMPARE_WIDTH-1:0]             value    , /// Value of each entry
        output var logic [REQUESTS-1:0]                                location , /// Location of the selected entry (onehot)
        output var logic [__std_utils::clog2_clipped(REQUESTS, 1)-1:0] index    , /// Index of the selected entry
        output var logic [COMPARE_WIDTH-1:0]                           max_value /// Value of the selected entry
    ) ;
        localparam int unsigned DEPTH       = $clog2(REQUESTS);
        localparam int unsigned INDEX_WIDTH = __std_utils::clog2_clipped(REQUESTS, 1);
        int unsigned                     stride                     ;
        int unsigned                     current_n                  ;
        logic        [REQUESTS-1:0]      current_location           ;
        logic        [INDEX_WIDTH-1:0]   current_index    [REQUESTS];
        logic        [COMPARE_WIDTH-1:0] current_value    [REQUESTS];
        int unsigned                     next_n                     ;
        logic        [REQUESTS-1:0]      next_location              ;
        logic        [INDEX_WIDTH-1:0]   next_index       [REQUESTS];
        logic        [COMPARE_WIDTH-1:0] next_value       [REQUESTS];

        next_n        = REQUESTS;
        next_location = '1;
        for (int i = 0; i < REQUESTS; i++) begin
            next_index[i] = INDEX_WIDTH'(i);
            next_value[i] = value[i];
        end

        for (int i = 0; i < DEPTH; i++) begin
            current_n        = next_n;
            current_location = next_location;
            current_index    = next_index;
            current_value    = next_value;

            next_n = (current_n / 2) + (current_n % 2);
            stride = 2 ** i;

            for (int j = 0; j < next_n; j++) begin
                logic select_even;

                if ((j + 1) == next_n && (current_n % 2) == 1) begin
                    select_even = 1'b1;
                end else begin
                    select_even = current_value[2 * j + 0] >= current_value[2 * j + 1];
                end

                if (select_even) begin
                    next_index[j] = current_index[2 * j + 0];
                    next_value[j] = current_value[2 * j + 0];
                end else begin
                    next_index[j] = current_index[2 * j + 1];
                    next_value[j] = current_value[2 * j + 1];
                end

                for (int k = 0; k < (2 * stride); k++) begin
                    int unsigned entry;
                    entry = 2 * stride * j + k;
                    if (entry < REQUESTS) begin
                        if (k < stride) begin
                            next_location[entry] = select_even && current_location[entry];
                        end else begin
                            next_location[entry] = !select_even && current_location[entry];
                        end
                    end
                end
            end
        end

        location  = next_location;
        index     = next_index[0];
        max_value = next_value[0];
    endfunction
    function automatic logic [REQUESTS-1:0] __std___bit_reverse__REQUESTS(
        input var logic [REQUESTS-1:0] bits
    ) ;
        logic [REQUESTS-1:0] ret;

        for (int i = 0; i < REQUESTS; i++) begin
            ret[i] = bits[REQUESTS - i - 1];
        end

        return ret;
    endfunction
    function automatic logic [__std_lzc_common_pkg::result_width(REQUESTS)-1:0] __std___lzc__REQUESTS(
        input var logic [REQUESTS-1:0] bits    , /// Input vector
        input var logic                from_msb /// Counting direction (true: from MSB, false: from LSB)
    ) ;
        localparam int unsigned RESULT_WIDTH = __std_lzc_common_pkg::result_width(REQUESTS);
        localparam int unsigned COUNT_WIDTH  = RESULT_WIDTH - 1;
        localparam int unsigned N_SPLITS     = (REQUESTS + 63) / 64;
        logic [REQUESTS-1:0]     input_bits;
        logic [RESULT_WIDTH-1:0] ret       ;

        if (from_msb) begin
            input_bits = __std___bit_reverse__REQUESTS(bits);
        end else begin
            input_bits = bits;
        end

        if (REQUESTS <= 4) begin
            __std_lzc_common_pkg::__result__4 ret4;
            ret4 = __std_lzc_common_pkg::lzc4(4'(input_bits));
            ret  = {ret4.all_zero, COUNT_WIDTH'(ret4.count)};
        end else if (REQUESTS <= 8) begin
            __std_lzc_common_pkg::__result__8 ret8;
            ret8 = __std_lzc_common_pkg::lzc8(8'(input_bits));
            ret  = {ret8.all_zero, COUNT_WIDTH'(ret8.count)};
        end else if (REQUESTS <= 16) begin
            __std_lzc_common_pkg::__result__16 ret16;
            ret16 = __std_lzc_common_pkg::lzc16(16'(input_bits));
            ret   = {ret16.all_zero, COUNT_WIDTH'(ret16.count)};
        end else if (REQUESTS <= 32) begin
            __std_lzc_common_pkg::__result__32 ret32;
            ret32 = __std_lzc_common_pkg::lzc32(32'(input_bits));
            ret   = {ret32.all_zero, COUNT_WIDTH'(ret32.count)};
        end else if (REQUESTS <= 64) begin
            __std_lzc_common_pkg::__result__64 ret64;
            ret64 = __std_lzc_common_pkg::lzc64(64'(input_bits));
            ret   = {ret64.all_zero, COUNT_WIDTH'(ret64.count)};
        end else begin
            ret = '1;
            for (int i = 0; i < N_SPLITS; i++) begin
                __std_lzc_common_pkg::__result__64 ret64;

                ret64 = __std_lzc_common_pkg::lzc64(64'((input_bits >> (64 * i))));
                if (!ret64.all_zero) begin
                    ret = (RESULT_WIDTH'((i << 6))) | (RESULT_WIDTH'(ret64.count));
                    break;
                end
            end
        end

        return ret;
    endfunction
endmodule
//# sourceMappingURL=fixed_priority_arbiter.sv.map
