module tb;
  reg clk=0, reset=1;
  reg [1:0] req=0, write=0;
  reg [11:0] addr=0;
  reg [63:0] wdata=0;
  wire [1:0] ready,rsp;
  wire [63:0] rdata;
  reg [31:0] model [0:63];
  reg [63:0] expected;
  reg [1:0] expected_ready, expected_rsp, accepted=3;
  reg [3:0] prefer_one=0;
  integer i,m,seed=16373;
  tcm dut(.*);
  always #5 clk=~clk;

  task automatic check_cycle;
    begin
      @(posedge clk);
      expected_ready=req;
      if ((&req) && addr[1:0]==addr[7:6]) begin
        expected_ready=prefer_one[addr[1:0]] ? 2 : 1;
        prefer_one[addr[1:0]]=expected_ready[0];
      end
      if ((ready & req) !== expected_ready) $fatal(1,"acceptance cycle %0d",i);
      accepted=expected_ready;
      expected_rsp=expected_ready & ~write;
      for (m=0;m<2;m=m+1)
        if (expected_ready[m]) begin
          if (write[m]) model[addr[m*6+:6]]=wdata[m*32+:32];
          else expected[m*32+:32]=model[addr[m*6+:6]];
        end
      #1;
      if (rsp !== expected_rsp) $fatal(1,"response cycle %0d",i);
      for (m=0;m<2;m=m+1)
        if (expected_rsp[m] && rdata[m*32+:32] !== expected[m*32+:32])
          $fatal(1,"data cycle %0d master %0d",i,m);
      @(negedge clk);
    end
  endtask

  initial begin
    @(negedge clk); reset=0;
    for (i=0;i<64;i=i+2) begin
      addr[5:0]=i; addr[11:6]=i+1;
      req=3; write=3;
      wdata={$random(seed),$random(seed)};
      check_cycle;
    end
    for (i=0;i<500;i=i+1) begin
      for (m=0;m<2;m=m+1)
        if (!req[m] || accepted[m]) begin
          req[m]=i%13!=0;
          write[m]=$random(seed);
          wdata[m*32+:32]=$random(seed);
          addr[m*6+:6]=$random(seed);
          if (i<30) addr[m*6+:2]=0;
        end
      check_cycle;
    end
    $finish;
  end
endmodule
