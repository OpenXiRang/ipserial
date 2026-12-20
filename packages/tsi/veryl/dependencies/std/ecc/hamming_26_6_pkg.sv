package __std_hamming_26_6_pkg;
    // data width = 26 check width = 6
    // row[5]: 11111010101010101010101010 | 100000
    // row[4]: 11110101010101010110101010 | 010000
    // row[3]: 11101101010110101001010110 | 001000
    // row[2]: 11011101101001011001011001 | 000100
    // row[1]: 10111110011001100101100101 | 000010
    // row[0]: 01111110100110010110010101 | 000001

    localparam int unsigned DATA_WIDTH  = 26;
    localparam int unsigned CHECK_WIDTH = 6;
    localparam int unsigned CODE_WIDTH  = DATA_WIDTH + CHECK_WIDTH;

    // Coefficient matrix for check-bit generation.
    localparam bit [DATA_WIDTH-1:0] ENCODE_MATRIX_ROW_0 = 26'h1fa6595; // check[0] (15 ones)
    localparam bit [DATA_WIDTH-1:0] ENCODE_MATRIX_ROW_1 = 26'h2f99965; // check[1] (15 ones)
    localparam bit [DATA_WIDTH-1:0] ENCODE_MATRIX_ROW_2 = 26'h3769659; // check[2] (15 ones)
    localparam bit [DATA_WIDTH-1:0] ENCODE_MATRIX_ROW_3 = 26'h3b56a56; // check[3] (15 ones)
    localparam bit [DATA_WIDTH-1:0] ENCODE_MATRIX_ROW_4 = 26'h3d555aa; // check[4] (15 ones)
    localparam bit [DATA_WIDTH-1:0] ENCODE_MATRIX_ROW_5 = 26'h3eaaaaa; // check[5] (15 ones)

    // Syndrome produced by a single-bit error at each code bit.
    localparam bit [CHECK_WIDTH-1:0] ERROR_SYNDROME [CODE_WIDTH] = '{
        6'h01, // check[0]
        6'h02, // check[1]
        6'h04, // check[2]
        6'h08, // check[3]
        6'h10, // check[4]
        6'h20, // check[5]
        6'h07, // data[0]
        6'h38, // data[1]
        6'h0b, // data[2]
        6'h34, // data[3]
        6'h0d, // data[4]
        6'h32, // data[5]
        6'h0e, // data[6]
        6'h31, // data[7]
        6'h13, // data[8]
        6'h2c, // data[9]
        6'h15, // data[10]
        6'h2a, // data[11]
        6'h16, // data[12]
        6'h29, // data[13]
        6'h19, // data[14]
        6'h26, // data[15]
        6'h1a, // data[16]
        6'h25, // data[17]
        6'h1c, // data[18]
        6'h23, // data[19]
        6'h1f, // data[20]
        6'h2f, // data[21]
        6'h37, // data[22]
        6'h3b, // data[23]
        6'h3d, // data[24]
        6'h3e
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
        check[5] = ^(ENCODE_MATRIX_ROW_5 & data);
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
//# sourceMappingURL=hamming_26_6_pkg.sv.map
