#!/bin/bash
set -eu
cd /workspace
cat >design.v <<'RTL'
module crossbar(
  input clk, reset,
  input [3:0] in_valid, output reg [3:0] in_ready,
  input [259:0] in_req,
  output reg [3:0] rsp_valid, input [3:0] rsp_ready,
  output reg [135:0] rsp_data,
  output reg [3:0] ce, we, output reg [31:0] row,
  output reg [127:0] wdata, input [127:0] rdata
);
  // Rotating mask per bank, one outstanding operation per initiator.
  reg [3:0] mask [0:3], grant [0:3];
  reg [3:0] eligible, masked, fresh, reading;
  reg [1:0] bank [0:3];
  reg [31:0] saved [0:3];
  integer i, b, j;
  always @* begin
    in_ready = 0;
    ce = 0;
    we = 0;
    row = 0;
    wdata = 0;
    rsp_data = 0;
    for (i=0;i<4;i=i+1)
      if (reading[i])
        rsp_data[34*i+:32] = fresh[i] ? rdata[32*bank[i]+:32] : saved[i];
    for (b=0;b<4;b=b+1) begin
      for (i=0;i<4;i=i+1)
        eligible[i] = !reset && in_valid[i] && (!rsp_valid[i] || rsp_ready[i]) && in_req[65*i+34+:2]==b;
      masked = eligible & mask[b];
      if (!masked) masked = eligible;
      grant[b] = masked & -masked;
      in_ready = in_ready | grant[b];
      ce[b] = |grant[b];
      for (i=0;i<4;i=i+1)
        if (grant[b][i]) begin
          we[b] = in_req[65*i+64];
          row[8*b+:8] = in_req[65*i+36+:8];
          wdata[32*b+:32] = in_req[65*i+:32];
        end
    end
  end
  always @(posedge clk) begin
    if (reset) begin
      rsp_valid <= 0;
      fresh <= 0;
      reading <= 0;
      for (j=0;j<4;j=j+1) mask[j] <= 0;
    end else begin
      rsp_valid <= (rsp_valid & ~rsp_ready) | in_ready;
      fresh <= in_ready;
      for (j=0;j<4;j=j+1) begin
        if (ce[j]) mask[j] <= -(grant[j] << 1);
        if (in_ready[j]) begin
          bank[j] <= in_req[65*j+34+:2];
          reading[j] <= !in_req[65*j+64];
        end
        // The macro output may change even if the client is stalled.
        if (fresh[j] && reading[j] && !rsp_ready[j])
          saved[j] <= rdata[32*bank[j]+:32];
      end
    end
  end
endmodule
RTL
cat >tb.sv <<'TB'
module tb;
  reg clk=0, reset=1;
  always #5 clk=~clk;
  reg [3:0] in_valid=0, rsp_ready=0;
  reg [259:0] in_req=0;
  wire [3:0] in_ready, rsp_valid;
  wire [135:0] rsp_data;
  sram_system dut(.*);
  initial begin
    @(negedge clk); reset=0;
    in_valid=2; in_req[65+:65]={1'b1,32'hffc,32'h12345678};
    @(posedge clk); if (in_ready[1]!==1) $fatal;
    @(negedge clk); in_valid=4; rsp_ready=2;
    in_req[130+:65]={1'b0,32'hffc,32'h0};
    @(posedge clk);
    if (in_ready[2]!==1 || rsp_valid!==2 || rsp_data[34+:34]!==0) $fatal;
    @(negedge clk); in_valid=1; rsp_ready=1;
    in_req[0+:65]={1'b1,32'hffc,32'hfeedabcd};
    @(posedge clk); if (in_ready[0]!==1) $fatal;
    @(negedge clk); in_valid=0;
    repeat (3) begin
      @(posedge clk);
      if (rsp_valid[2]!==1 || rsp_data[68+:34]!==34'h012345678) $fatal;
    end
    @(negedge clk); rsp_ready=4;
    repeat (2) @(posedge clk);
    if (rsp_valid!==0) $fatal;
    $finish;
  end
endmodule
TB
cat >report.md <<'REPORT'
Four round-robin arbiters issue directly to independent single-port banks.
A read returns one edge after its command. A per-client register captures
stalled data so the next bank operation cannot overwrite it. The local test
writes the last word, reads it from another lane, then overwrites it while
the reader is stalled for three cycles. Use bash run-flow.sh for ASAP7 area.
REPORT
