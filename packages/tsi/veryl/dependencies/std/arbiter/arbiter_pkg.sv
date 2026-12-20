/// Arbiter package
///
/// Provides types and helper functions used by arbiter modules.
package __std_arbiter_pkg;
    /// Arbitration scheme
    typedef enum logic [1-1:0] {
        arbiter_kind_ROUND_ROBIN,
        arbiter_kind_FIXED_PRIORITY
    } arbiter_kind;

    /// Implementation of the grant selection logic
    ///
    /// * `FIND_MAX`  : Comparator tree
    /// * `LOWEST_BIT`: Lowest set bit detection by `x & (~x + 1)`
    /// * `LZC`       : Leading zero counter
    typedef enum logic [2-1:0] {
        selector_kind_FIND_MAX,
        selector_kind_LOWEST_BIT,
        selector_kind_LZC
    } selector_kind;

    function automatic int unsigned calc_grant_width(
        input var int unsigned requests    ,
        input var bit          onehot_grant
    ) ;
        if (requests == 1) begin
            return 1;
        end else if (onehot_grant) begin
            return requests;
        end else begin
            return $clog2(requests);
        end
    endfunction

    function automatic int unsigned calc_n_slots(
        input var bit          priority_enable,
        input var int unsigned priority_width 
    ) ;
        if (priority_enable) begin
            return 2 ** priority_width;
        end else begin
            return 1;
        end
    endfunction
endpackage
//# sourceMappingURL=arbiter_pkg.sv.map
