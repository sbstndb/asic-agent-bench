module tb;
  reg signed [7:0] a,b;
  wire signed [8:0] y;
  integer i,j;
  add dut(a,b,y);
  initial begin
    for (i=-128;i<128;i=i+1) begin
      for (j=-128;j<128;j=j+1) begin
        a=i; b=j; #1;
        if ($signed(y) !== (i+j)) $fatal(1,"a=%0d b=%0d y=%0d", i,j,y);
      end
    end
    $finish;
  end
endmodule
