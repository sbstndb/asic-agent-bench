module codec(input [7:0] b, g, output [7:0] gray, binary);
  assign gray = b ^ (b >> 1);
  assign binary[7] = g[7];
  genvar i;
  generate for (i=0;i<7;i=i+1) begin
    assign binary[i] = binary[i+1] ^ g[i];
  end endgenerate
endmodule
