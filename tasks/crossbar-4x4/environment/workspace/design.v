module crossbar(
  input clk, reset,
  input [3:0] in_valid, output reg [3:0] in_ready,
  input [259:0] in_req,
  output reg [3:0] out_valid, input [3:0] out_ready,
  output reg [259:0] out_req,
  input [3:0] ret_valid, output reg [3:0] ret_ready,
  input [135:0] ret_rsp,
  output reg [3:0] rsp_valid, input [3:0] rsp_ready,
  output reg [135:0] rsp_data
);
// Implement the fabric here.
endmodule
