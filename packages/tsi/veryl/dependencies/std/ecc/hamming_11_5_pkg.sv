package __std_hamming_11_5_pkg;
    // data width = 11 check width = 5
    // row[4]: 11011011010 | 10000
    // row[3]: 11100110110 | 01000
    // row[2]: 10111010101 | 00100
    // row[1]: 11010101101 | 00010
    // row[0]: 10101101011 | 00001

    localparam int unsigned DATA_WIDTH  = 11;
    localparam int unsigned CHECK_WIDTH = 5;
    localparam int unsigned CODE_WIDTH  = DATA_WIDTH + CHECK_WIDTH;

    // Coefficient matrix for check-bit generation.
    localparam bit [DATA_WIDTH-1:0] ENCODE_MATRIX_ROW_0 = 11'h56b; // check[0] (7 ones)
    localparam bit [DATA_WIDTH-1:0] ENCODE_MATRIX_ROW_1 = 11'h6ad; // check[1] (7 ones)
    localparam bit [DATA_WIDTH-1:0] ENCODE_MATRIX_ROW_2 = 11'h5d5; // check[2] (7 ones)
    localparam bit [DATA_WIDTH-1:0] ENCODE_MATRIX_ROW_3 = 11'h736; // check[3] (7 ones)
    localparam bit [DATA_WIDTH-1:0] ENCODE_MATRIX_ROW_4 = 11'h6da; // check[4] (7 ones)

    // Syndrome produced by a single-bit error at each code bit.
    localparam bit [CHECK_WIDTH-1:0] ERROR_SYNDROME [CODE_WIDTH] = '{
        5'h01, // check[0]
        5'h02, // check[1]
        5'h04, // check[2]
        5'h08, // check[3]
        5'h10, // check[4]
        5'h07, // data[0]
        5'h19, // data[1]
        5'h0e, // data[2]
        5'h13, // data[3]
        5'h1c, // data[4]
        5'h0b, // data[5]
        5'h15, // data[6]
        5'h16, // data[7]
        5'h0d, // data[8]
        5'h1a, // data[9]
        5'h1f
    };

    typedef struct packed {
        logic [CODE_WIDTH-1:0] error_pos; // error position (one-hot, [CHECK_WIDTH-1:0]=check, upper=data)
        logic                  corrected; // a single-bit error was located and corrected
        logic                  detected ; // an uncorrectable error was detected
    } decode_result;

    /// Compute the check bits (AND with the coefficient matrix, then XOR reduction).
    function automatic logic [CHECK_WIDTH-1:0] encode(
        input var logic [DATA_WIDTH-1:0] data
    ) ;
        logic [CHECK_WIDTH-1:0] check   ;
        check[0] = ^(ENCODE_MATRIX_ROW_0 & data);
        check[1] = ^(ENCODE_MATRIX_ROW_1 & data);
        check[2] = ^(ENCODE_MATRIX_ROW_2 & data);
        check[3] = ^(ENCODE_MATRIX_ROW_3 & data);
        check[4] = ^(ENCODE_MATRIX_ROW_4 & data);
        return check;
    endfunction

    /// Compute the syndrome (received check bits ^ recomputed check bits).
    function automatic logic [CHECK_WIDTH-1:0] calc_syndrome(
        input var logic [CODE_WIDTH-1:0] code
    ) ;
        logic [DATA_WIDTH-1:0]  data ;
        logic [CHECK_WIDTH-1:0] check;
        data  = code[CODE_WIDTH - 1-:DATA_WIDTH];
        check = code[0+:CHECK_WIDTH];
        return encode(data) ^ check;
    endfunction

    /// Determine the error position and flags (corrected/detected) from the syndrome.
    /// A data-bit correction is honored only while its index is below the active width.
    function automatic decode_result decode(
        input var logic        [CHECK_WIDTH-1:0] syndrome,
        input var int unsigned                   width   
    ) ;
        decode_result result;

        // Each bit compares the syndrome with its own H column, so the comparisons are
        // independent of each other. A non-zero syndrome that matches no column (including
        // a data bit beyond the active width) leaves error_pos zero and is reported as detected.
        for (int i = 0; i < CODE_WIDTH; i++) begin
            result.error_pos[i] = syndrome == ERROR_SYNDROME[i] && i < CHECK_WIDTH + width;
        end

        result.corrected = result.error_pos != '0;
        result.detected  = syndrome != '0 && !result.corrected;
        return result;
    endfunction
endpackage
//# sourceMappingURL=hamming_11_5_pkg.sv.map
