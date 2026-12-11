module counter(input clk, reset, enable, output reg [2:0] count);
  always @(posedge clk)
    if (reset) count <= 0;
    else if (enable) count <= count + 1'b1;
endmodule
