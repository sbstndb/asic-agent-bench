// Local development copy. The controller provides the official wrapper and constraints.
module sram_system(
  input clk, reset,
  input [3:0] in_valid, output [3:0] in_ready,
  input [259:0] in_req,
  output [3:0] rsp_valid, input [3:0] rsp_ready,
  output [135:0] rsp_data
);
  wire [3:0] ce, we;
  wire [31:0] row;
  wire [127:0] wdata, rdata;
  crossbar fabric(.clk(clk), .reset(reset), .in_valid(in_valid), .in_ready(in_ready),
    .in_req(in_req), .rsp_valid(rsp_valid), .rsp_ready(rsp_ready), .rsp_data(rsp_data),
    .ce(ce), .we(we), .row(row), .wdata(wdata), .rdata(rdata));
  genvar b;
  generate for (b=0;b<4;b=b+1) begin: banks
    fakeram7_256x32 ram(.clk(clk), .ce_in(ce[b]), .we_in(we[b]),
      .addr_in(row[8*b+:8]), .wd_in(wdata[32*b+:32]), .rd_out(rdata[32*b+:32]));
  end endgenerate
endmodule
