module bridge;
  reg clk=0, reset;
  reg [7:0] in_valid, rsp_ready;
  reg [775:0] in_req;
  wire [7:0] in_ready, rsp_valid;
  wire [527:0] rsp_data;
  sram_system dut(.*);
  initial forever begin
    if ($fscanf(32'h80000000,"%h %h %h %h",reset,in_valid,in_req,rsp_ready)!=4) $finish;
    #5;
    $display("%b %b %b %b %b %b %b", in_ready, dut.ce, dut.we, dut.row,
             dut.wdata, rsp_valid, rsp_data);
    $fflush();
    #1 clk=1; #4 clk=0;
  end
endmodule
