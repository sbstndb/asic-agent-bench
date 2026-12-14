module bridge;
  reg clk=0, reset;
  reg [3:0] in_valid, out_ready, ret_valid, rsp_ready;
  reg [259:0] in_req;
  reg [135:0] ret_rsp;
  wire [3:0] in_ready, out_valid, ret_ready, rsp_valid;
  wire [259:0] out_req;
  wire [135:0] rsp_data;
  crossbar dut(.*);
  initial forever begin
    if ($fscanf(32'h80000000,"%h %h %h %h %h %h %h",reset,in_valid,in_req,out_ready,ret_valid,ret_rsp,rsp_ready)!=7) $finish;
    #5;
    $display("%b %b %b %b %b %b",in_ready,out_valid,out_req,ret_ready,rsp_valid,rsp_data);
    $fflush();
    #1 clk=1; #4 clk=0;
  end
endmodule
