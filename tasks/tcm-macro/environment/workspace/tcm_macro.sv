module tcm_macro (
  input clk, reset,
  input [1:0] req, write,
  input [19:0] addr,
  input [63:0] wdata,
  output reg [1:0] ready,
  output reg [1:0] rsp,
  output wire [63:0] rdata
);
  // Integrate the four macros and arbitrate their ports.
endmodule
