module tb;
  reg clk=0, reset=1, enable=0;
  wire [2:0] count;
  integer i, expected=0;
  counter dut(.*);
  always #5 clk=~clk;
  initial begin
    @(negedge clk);
    for (i=0;i<100;i=i+1) begin
      reset=i==36;
      enable=i%5!=1;
      if (reset) expected=0;
      else if (enable) expected=(expected+1)%7;
      @(negedge clk);
      if (count !== expected) $fatal(1,"cycle %0d got %0d expected %0d",i,count,expected);
    end
    $finish;
  end
endmodule
