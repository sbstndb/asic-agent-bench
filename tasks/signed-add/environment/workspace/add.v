module add(input signed [7:0] a, b, output signed [8:0] y);
  assign y = {1'b0,a} + {1'b0,b};
endmodule
