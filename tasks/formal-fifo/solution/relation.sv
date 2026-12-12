module relation(input [1:0] count, n, input rd,
                input [3:0] x, y, head, tail, output ok);
  assign ok = count <= 2 && count == n &&
              (count == 0 || head == (rd ? y : x)) &&
              (count != 2 || tail == (rd ? x : y));
endmodule
