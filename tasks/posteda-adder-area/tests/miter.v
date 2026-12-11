module miter(input [31:0] a, b, output match);
    wire [32:0] observed;
    wire [32:0] expected = {1'b0,a} + {1'b0,b};
    adder32 dut(.A(a), .B(b), .S(observed[31:0]), .C32(observed[32]));
    assign match = observed == expected;
endmodule
