module alu(
  input clk, reset, in_valid, out_ready,
  output in_ready,
  input [31:0] a,b,
  output reg out_valid,
  output reg [31:0] result
);
  assign in_ready = !out_valid;
  genvar i;
  generate for (i=0;i<4;i=i+1) begin : lane
    wire signed [8:0] sum = $signed(a[i*8+:8]) + $signed(b[i*8+:8]);
    always @(posedge clk)
      if (!reset && in_valid && in_ready)
        result[i*8+:8] <= sum[8:7] == 2'b01 ? 8'h7f :
                            sum[8:7] == 2'b10 ? 8'h80 : sum[7:0];
  end endgenerate
  always @(posedge clk)
    if (reset) out_valid <= 1'b0;
    else if (in_valid && in_ready) out_valid <= 1'b1;
    else if (out_ready) out_valid <= 1'b0;
endmodule
