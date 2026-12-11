module tb #(parameter ADDR=2, WHALF=3, RHALF=5);
  reg wclk=0,rclk=0,wreset=1,rreset=1,wvalid=0,rready=0;
  reg wpause=0,rpause=0;
  reg [7:0] wdata=0;
  wire wready,rvalid;
  wire [7:0] rdata;
  reg [7:0] expected [0:399];
  reg [7:0] stalled_value;
  reg stalled=0;
  integer writes=0, reads=0, tick=0;
  async_fifo #(.ADDR(ADDR)) dut(.*);
  always #(2*WHALF) if (!wpause) wclk=~wclk;
  initial begin
    #1;
    forever #(2*RHALF) if (!rpause) rclk=~rclk;
  end
  always @(posedge wclk)
    if (!wreset && wvalid && wready) begin
      expected[writes]=wdata;
      writes=writes+1;
    end
  always @(negedge wclk)
    if (!wreset) begin
      wvalid=writes<400;
      wdata=(writes*113) ^ (writes>>2);
    end
  always @(negedge rclk)
    if (!rreset) begin
      tick=tick+1;
      rready=(tick%13>=4);
    end
  always @(posedge rclk)
    if (!rreset) begin
      if (stalled && (!rvalid || rdata !== stalled_value))
        $fatal(1,"output changed under stall");
      if (rvalid && rready) begin
        if (reads>=writes || rdata !== expected[reads])
          $fatal(1,"wrong read %0d, writes=%0d",reads,writes);
        reads=reads+1;
      end
      stalled=rvalid && !rready;
      stalled_value=rdata;
    end
  initial begin
    repeat(4) @(negedge wclk);
    repeat(4) @(negedge rclk);
    rreset=0;
    @(negedge wclk); wreset=0;
    #320; @(negedge rclk); rpause=1;
    #211; rpause=0;
    #500; @(negedge wclk); wpause=1;
    #149; wpause=0;
  end
  initial begin
    wait(reads==400);
    repeat(16) @(negedge rclk);
    if (rvalid || reads!=writes) $fatal(1,"unexpected trailing data");
    $finish;
  end
  initial begin #200000; $fatal(1,"timeout"); end
endmodule
