module tb;
  reg clk=0, reset=1, in_valid=0, out_ready=0;
  reg [7:0] in_data;
  wire in_ready,out_valid;
  wire [7:0] out_data;
  reg occupied=0;
  reg [7:0] data;
  integer i;
  stream dut(.*);
  always #5 clk=~clk;
  initial begin
    @(negedge clk); reset=0;
    for (i=0;i<200;i=i+1) begin
      in_valid=(i%7!=4);
      out_ready=(i%11>=4);
      in_data=(i*93)^7;
      @(posedge clk);
      if (out_valid !== occupied || in_ready !== (!occupied || out_ready))
        $fatal(1,"handshake cycle %0d",i);
      if (occupied && out_data !== data) $fatal(1,"data cycle %0d",i);
      if (in_ready) begin occupied=in_valid; data=in_data; end
      @(negedge clk);
    end
    $finish;
  end
endmodule
