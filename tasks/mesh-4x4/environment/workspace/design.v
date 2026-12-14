module router(
  input clk, reset, input [3:0] node,
  input [4:0] in_valid, output reg [4:0] in_ready,
  input [199:0] in_flit,
  output reg [4:0] out_valid, input [4:0] out_ready,
  output reg [199:0] out_flit
);
// Implement the fabric here.
endmodule
