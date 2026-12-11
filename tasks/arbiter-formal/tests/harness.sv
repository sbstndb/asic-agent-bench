module formal_top(input clk, reset, ready, input [1:0] req, output [1:0] grant);
  arbiter dut(clk, reset, ready, req, grant);
  monitor properties(clk, reset, ready, req, grant);
endmodule
