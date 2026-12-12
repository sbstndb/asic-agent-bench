module miter(input [7:0] b, g, output good);
  wire [7:0] gray, binary, next, decoded;
  codec current(b,g,gray,binary);
  codec successor(b+8'd1,gray,next,decoded);
  wire [7:0] diff = gray ^ next;
  assign good = gray == (b ^ (b >> 1)) && (binary ^ (binary >> 1)) == g &&
                decoded == b && diff != 0 && (diff & (diff-8'd1)) == 0;
endmodule
