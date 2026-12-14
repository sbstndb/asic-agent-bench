// Local development copy. The controller provides the official wrapper and constraints.
module sram_system(
  input clk, reset,
  input [7:0] in_valid, output [7:0] in_ready,
  input [775:0] in_req,
  output [7:0] rsp_valid, input [7:0] rsp_ready,
  output [527:0] rsp_data
);
  wire [7:0] ce, we;
  wire [63:0] row;
  wire [511:0] wdata, rdata;
  crossbar fabric(.clk(clk), .reset(reset), .in_valid(in_valid), .in_ready(in_ready),
    .in_req(in_req), .rsp_valid(rsp_valid), .rsp_ready(rsp_ready), .rsp_data(rsp_data),
    .ce(ce), .we(we), .row(row), .wdata(wdata), .rdata(rdata));
  genvar b, h;
  generate for (b=0;b<8;b=b+1) begin: banks
    for (h=0;h<2;h=h+1) begin: halves
      fakeram7_256x32 ram(.clk(clk), .ce_in(ce[b]), .we_in(we[b]),
        .addr_in(row[8*b+:8]), .wd_in(wdata[64*b+32*h+:32]),
        .rd_out(rdata[64*b+32*h+:32]));
    end
  end endgenerate
endmodule
