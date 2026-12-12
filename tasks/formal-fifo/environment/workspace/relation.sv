module relation(input [1:0] count, n, input rd,
                input [3:0] x, y, head, tail, output ok);
  assign ok = count == n;
endmodule
