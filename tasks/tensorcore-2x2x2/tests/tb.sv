module tb;
  reg clk=0, reset=1, in_valid=0, out_ready=0;
  reg [31:0] a,b;
  reg [127:0] c;
  wire in_ready,out_valid;
  wire [127:0] result;
  reg [127:0] expected;
  integer t,i,j,k,cycles,total;
  integer seed=32'h8264cc9b;
  tensor_core dut(.*);
  always #5 clk=~clk;

  initial begin
    @(negedge clk); reset=0;
    for (t=0;t<100;t=t+1) begin
      a=$random(seed); b=$random(seed);
      c={$random(seed),$random(seed),$random(seed),$random(seed)};
      if (t==0) begin a=32'h807f807f; b=32'h80807f7f; c={4{32'h7fffffff}}; end
      for (i=0;i<2;i=i+1)
        for (j=0;j<2;j=j+1) begin
          total=c[(i*2+j)*32+:32];
          for (k=0;k<2;k=k+1)
            total=total+$signed(a[(i*2+k)*8+:8])*$signed(b[(k*2+j)*8+:8]);
          expected[(i*2+j)*32+:32]=total;
        end
      in_valid=1;
      @(posedge clk);
      while (!in_ready) @(posedge clk);
      @(negedge clk); in_valid=0; a=0; b=0; c=0;
      cycles=0;
      while (!out_valid && cycles<32) begin @(negedge clk); cycles=cycles+1; end
      repeat (1+t%5) begin
        if (!out_valid || result !== expected) $fatal(1,"transaction %0d",t);
        @(negedge clk);
      end
      if (t==20) begin
        reset=1;
        @(negedge clk); reset=0;
        if (out_valid) $fatal(1,"reset failed to discard result");
      end else begin
        out_ready=1;
        @(negedge clk); out_ready=0;
      end
    end
    $finish;
  end
  initial begin #100000; $fatal(1,"timeout"); end
endmodule
