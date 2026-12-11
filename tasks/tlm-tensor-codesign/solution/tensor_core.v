module tensor_core(
  input clk, reset, in_valid, out_ready,
  output in_ready,
  input [31:0] a,b,
  input [127:0] c,
  output reg out_valid,
  output reg [127:0] result
);
  assign in_ready = !out_valid;
  genvar i,j;
  generate for (i=0;i<2;i=i+1) begin : row
    for (j=0;j<2;j=j+1) begin : col
      wire signed [15:0] p0 = $signed(a[(i*2)*8+:8]) * $signed(b[j*8+:8]);
      wire signed [15:0] p1 = $signed(a[(i*2+1)*8+:8]) * $signed(b[(2+j)*8+:8]);
      wire signed [32:0] acc = {c[(i*2+j)*32+31],c[(i*2+j)*32+:32]};
      wire signed [32:0] total = acc + {{17{p0[15]}},p0} + {{17{p1[15]}},p1};
      always @(posedge clk)
        if (!reset && in_valid && in_ready)
          result[(i*2+j)*32+:32] <= total[32:31] == 2'b01 ? 32'h7fffffff :
                                     total[32:31] == 2'b10 ? 32'h80000000 : total[31:0];
    end
  end endgenerate
  always @(posedge clk)
    if (reset) out_valid <= 1'b0;
    else if (in_valid && in_ready) out_valid <= 1'b1;
    else if (out_ready) out_valid <= 1'b0;
endmodule
