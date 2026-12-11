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

    // Exact common unit is 2^-149. FP8 products are integer multiples
    // of 2^-18. Binary32 normals use mantissa * 2^(E-1) common units.
    function automatic [31:0] fp_step(
        input [7:0] lhs, rhs,
        input [31:0] acc
    );
        reg [3:0] lhs_exp, rhs_exp;
        reg [7:0] product_mantissa;
        reg [4:0] product_exponent;
        reg [23:0] acc_mantissa;
        reg product_sign;
        reg [278:0] product_magnitude, acc_magnitude, magnitude, shifted;
        reg signed [278:0] exact;
        reg sign;
        reg [24:0] rounded;
        reg [8:0] leading, cut;
        reg [7:0] exponent;
        reg sticky, guard_bit;
        integer i;
        begin
            lhs_exp = lhs[6:3] == 0 ? 4'd1 : lhs[6:3];
            rhs_exp = rhs[6:3] == 0 ? 4'd1 : rhs[6:3];
            product_mantissa = {lhs[6:3] != 0, lhs[2:0]} *
                               {rhs[6:3] != 0, rhs[2:0]};
            product_exponent = {1'b0,lhs_exp} + {1'b0,rhs_exp} - 5'd2;
            product_magnitude = {{140{1'b0}},product_mantissa,{131{1'b0}}}
                                << product_exponent;
            product_sign = lhs[7] ^ rhs[7];
            acc_mantissa = {acc[30:23] != 0, acc[22:0]};
            acc_magnitude = {{255{1'b0}},acc_mantissa}
                            << (acc[30:23] == 0 ? 8'd0 : acc[30:23]-8'd1);
            exact = (product_sign ? -$signed(product_magnitude) : $signed(product_magnitude))
                    + (acc[31] ? -$signed(acc_magnitude) : $signed(acc_magnitude));
            sign = exact[278];
            magnitude = sign ? -exact : exact;

            // Normalize to 24 significand bits. Use all discarded bits
            // to round correctly even when an addition is near a tie.
            leading = 0;
            for (i=0;i<278;i=i+1)
                if (magnitude[i]) leading = 9'(i);
            if (magnitude == 0) begin
                fp_step = {acc[31] && product_sign && acc_mantissa == 0 &&
                           product_mantissa == 0,31'd0};
            end else if (leading < 23) begin
                fp_step = {sign,8'd0,magnitude[22:0]};
            end else begin
                cut = leading - 9'd23;
                shifted = magnitude >> cut;
                rounded = {1'b0,shifted[23:0]};
                guard_bit = (cut != 0) && magnitude[cut-1'b1];
                sticky = 0;
                for (i=0;i<278;i=i+1)
                    if (i+1 < cut) sticky = sticky | magnitude[i];
                if (guard_bit && (sticky || rounded[0])) rounded = rounded + 1'b1;
                exponent = 8'(leading - 9'd22);
                if (rounded[24]) fp_step = {sign,exponent+8'd1,23'd0};
                else fp_step = {sign,exponent,rounded[22:0]};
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
