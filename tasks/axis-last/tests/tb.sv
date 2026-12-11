module tb;
  reg clk=0, reset=1, start=0, tready=0;
  wire tvalid,tlast;
  wire [15:0] tdata;
  wire [1:0] tkeep;
  integer beat=0, cycle;
  packet_source dut(.*);
  always #5 clk=~clk;
  always @(posedge clk) if (!reset && tvalid) begin
    case (beat)
      0: if ({tlast,tkeep,tdata} !== {1'b0,2'b11,16'h2211}) $fatal(1,"first beat");
      1: if ({tlast,tkeep,tdata} !== {1'b1,2'b01,16'h0033}) $fatal(1,"last beat");
      default: $fatal(1,"extra beat");
    endcase
    if (tready) beat=beat+1;
  end
  initial begin
    @(negedge clk); reset=0; start=1;
    @(negedge clk); start=0;
    for (cycle=0; cycle<12; cycle=cycle+1) begin
      tready=(cycle==2 || cycle==7);
      @(negedge clk);
    end
    if (beat!=2 || tvalid) $fatal(1,"incomplete packet");
    $finish;
  end
endmodule
