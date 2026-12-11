module mixed_tensor (
    input clk, reset, in_valid, mode_fp8,
    output in_ready,
    input [127:0] a, b,
    input [511:0] c,
    output reg out_valid,
    input out_ready,
    output reg [511:0] result
);
    reg queued, queued_mode, active, active_mode;
    reg [127:0] queued_a, queued_b, work_a, work_b;
    reg [511:0] queued_c;
    reg [5:0] index;
    wire [3:0] entry_index = index[5:2];
    wire [1:0] k = index[1:0];
    wire [7:0] a_word = work_a[{entry_index[3:2], k} * 8 +: 8];
    wire [7:0] b_word = work_b[{k, entry_index[1:0]} * 8 +: 8];
    wire [31:0] acc_word = result[entry_index * 32 +: 32];
    wire signed [15:0] int_product = $signed(a_word) * $signed(b_word);
    wire [31:0] int_next = acc_word + {{16{int_product[15]}}, int_product};
    wire [31:0] fp_next = fp_step(a_word, b_word, acc_word);

    assign in_ready = !reset && !queued;

    // Every finite E4M3 product is exactly representable in binary32.
    // Normalize that product, then align it with C using a sticky bit.
    function automatic [31:0] fp_step(
        input [7:0] lhs, rhs,
        input [31:0] acc
    );
        reg [3:0] lhs_exp, rhs_exp;
        reg [7:0] product_mantissa, lhs_e, rhs_e, large_e, small_e, e_out;
        reg [23:0] lhs_m, rhs_m, large_m, small_m;
        reg [26:0] large_ext, small_ext, aligned, normal, mask;
        reg [27:0] exact;
        reg [24:0] rounded;
        reg product_sign, sign, add_values;
        reg [7:0] shift_count;
        reg [4:0] leading;
        integer i;
        begin
            lhs_exp = lhs[6:3] == 0 ? 4'd1 : lhs[6:3];
            rhs_exp = rhs[6:3] == 0 ? 4'd1 : rhs[6:3];
            product_mantissa = {lhs[6:3] != 0, lhs[2:0]} *
                               {rhs[6:3] != 0, rhs[2:0]};
            product_sign = lhs[7] ^ rhs[7];
            leading = 0;
            for (i=0;i<8;i=i+1)
                if (product_mantissa[i]) leading = 5'(i);
            lhs_e = 8'd107 + {4'd0,lhs_exp} + {4'd0,rhs_exp} + {3'd0,leading};
            lhs_m = {16'd0,product_mantissa} << (5'd23 - leading);
            rhs_e = acc[30:23] == 0 ? 8'd1 : acc[30:23];
            rhs_m = {acc[30:23] != 0,acc[22:0]};

            if (product_mantissa == 0 && rhs_m == 0)
                fp_step = {acc[31] && product_sign,31'd0};
            else if (product_mantissa == 0)
                fp_step = acc;
            else if (rhs_m == 0)
                fp_step = {product_sign,lhs_e,lhs_m[22:0]};
            else begin
                add_values = product_sign == acc[31];
                if (lhs_e > rhs_e || (lhs_e == rhs_e && lhs_m >= rhs_m)) begin
                    large_e = lhs_e; large_m = lhs_m;
                    small_e = rhs_e; small_m = rhs_m;
                    sign = product_sign;
                end else begin
                    large_e = rhs_e; large_m = rhs_m;
                    small_e = lhs_e; small_m = lhs_m;
                    sign = acc[31];
                end
                large_ext = {large_m,3'd0};
                small_ext = {small_m,3'd0};
                shift_count = large_e - small_e;
                mask = (27'd1 << shift_count) - 1'b1;
                aligned = (small_ext >> shift_count) | {26'd0, |(small_ext & mask)};
                exact = add_values ? {1'b0,large_ext}+{1'b0,aligned}
                                   : {1'b0,large_ext}-{1'b0,aligned};
                e_out = large_e;
                if (exact[27]) begin
                    normal = exact[27:1] | {26'd0,exact[0]};
                    e_out = large_e + 1'b1;
                end else begin
                    leading = 0;
                    for (i=0;i<27;i=i+1)
                        if (exact[i]) leading = 5'(i);
                    shift_count = 8'd26 - {3'd0,leading};
                    if (shift_count >= large_e) shift_count = large_e - 1'b1;
                    normal = exact[26:0] << shift_count;
                    e_out = large_e - shift_count;
                end
                rounded = {1'b0,normal[26:3]};
                if (normal[2] && (normal[1] || normal[0] || rounded[0]))
                    rounded = rounded + 1'b1;
                if (exact == 0)
                    fp_step = 32'd0;
                else if (rounded[24])
                    fp_step = {sign,e_out+8'd1,23'd0};
                else if (e_out == 1 && !rounded[23])
                    fp_step = {sign,8'd0,rounded[22:0]};
                else
                    fp_step = {sign,e_out,rounded[22:0]};
            end
        end
    endfunction

    always @(posedge clk) begin
        if (reset) begin
            queued <= 0;
            active <= 0;
            out_valid <= 0;
            index <= 0;
        end else begin
            if (in_valid && in_ready) begin
                queued <= 1;
                queued_mode <= mode_fp8;
                queued_a <= a;
                queued_b <= b;
                queued_c <= c;
            end
            if (out_valid && out_ready)
                out_valid <= 0;
            if (!active && !out_valid && queued) begin
                queued <= 0;
                active <= 1;
                work_a <= queued_a;
                work_b <= queued_b;
                active_mode <= queued_mode;
                result <= queued_c;
                index <= 0;
            end else if (active) begin
                result[entry_index * 32 +: 32] <= active_mode ? fp_next : int_next;
                index <= index + 1'b1;
                if (&index) begin
                    out_valid <= 1;
                    active <= 0;
                end
            end
        end
    end
endmodule
