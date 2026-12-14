module crossbar(
  input clk, reset,
  input [3:0] in_valid, output reg [3:0] in_ready,
  input [259:0] in_req,
  output reg [3:0] rsp_valid, input [3:0] rsp_ready,
  output reg [135:0] rsp_data,
  output reg [3:0] ce, we, output reg [31:0] row,
  output reg [127:0] wdata, input [127:0] rdata
);
  // Implement arbitration, SRAM commands and response handling here.
endmodule
