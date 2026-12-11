module helper(input a, output y);
  assign y = !a;
endmodule
module pulse(input clk, input d, output reg q);
  always @(posedge clk) q <= d;
endmodule
