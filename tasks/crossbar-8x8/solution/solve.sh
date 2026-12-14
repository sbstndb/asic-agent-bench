#!/bin/bash
set -eu
cd /workspace
cat >design.v <<'RTL'
module crossbar(
  input clk, reset,
  input [7:0] in_valid, output reg [7:0] in_ready,
  input [775:0] in_req,
  output reg [7:0] rsp_valid, input [7:0] rsp_ready,
  output reg [527:0] rsp_data,
  output reg [7:0] ce, we, output reg [63:0] row,
  output reg [511:0] wdata, input [511:0] rdata
);
  // Stage 1 reserves a reply slot and registers a one-hot command per bank.
  // Stage 2 accesses SRAM. Stage 3 forwards its data or saves a stalled reply.
  reg [7:0] mask [0:7], grant [0:7];
  reg [7:0] eligible, masked, enable;
  reg [7:0] issued, returning, issued_read, return_read;
  reg [2:0] issued_bank [0:7], return_bank [0:7];
  reg [1:0] used [0:7];
  reg [63:0] head [0:7], tail [0:7], live [0:7];
  reg [7:0] space;
  integer i,b,j;
  always @* begin
    ce = reset ? 0 : enable;
    in_ready = 0;
    rsp_data = 0;
    for (i=0;i<8;i=i+1) begin
      live[i] = return_read[i] ? rdata[64*return_bank[i]+:64] : 0;
      rsp_valid[i] = (used[i]!=0) || returning[i];
      rsp_data[66*i+:64] = used[i]!=0 ? head[i] : live[i];
      space[i] = (used[i] + {1'b0,returning[i]} + {1'b0,issued[i]} < 2)
                 || (rsp_valid[i] && rsp_ready[i]);
    end
    for (b=0;b<8;b=b+1) begin
      for (i=0;i<8;i=i+1)
        eligible[i] = !reset && in_valid[i] && space[i] && in_req[97*i+67+:3]==b;
      masked = eligible & mask[b];
      if (!masked) masked = eligible;
      grant[b] = masked & -masked;
      in_ready = in_ready | grant[b];
    end
  end

  reg [72:0] command [0:7];
  integer m,k;
  always @* begin
    for (m=0;m<8;m=m+1) begin
      command[m] = 0;
      for (k=0;k<8;k=k+1)
        command[m] = command[m] | ({73{grant[m][k]}} &
          {in_req[97*k+96],in_req[97*k+70+:8],in_req[97*k+:64]});
    end
  end

  always @(posedge clk) begin
    if (reset) begin
      issued <= 0;
      returning <= 0;
      enable <= 0;
      for (j=0;j<8;j=j+1) begin
        mask[j] <= 0;
        used[j] <= 0;
      end
    end else begin
      issued <= in_ready;
      returning <= issued;
      return_read <= issued_read;
      for (j=0;j<8;j=j+1) begin
        enable[j] <= |grant[j];
        if (|grant[j]) mask[j] <= -(grant[j] << 1);
        {we[j],row[8*j+:8],wdata[64*j+:64]} <= command[j];
        issued_bank[j] <= in_req[97*j+67+:3];
        issued_read[j] <= !in_req[97*j+96];
        return_bank[j] <= issued_bank[j];

        // Simultaneous pop and push advances the FIFO without a bubble.
        if (rsp_valid[j] && rsp_ready[j]) begin
          if (used[j]==2) head[j] <= tail[j];
          else if (returning[j]) head[j] <= live[j];
          if (!returning[j]) used[j] <= used[j]-1;
        end else if (returning[j]) begin
          if (used[j]==0) head[j] <= live[j];
          else tail[j] <= live[j];
          used[j] <= used[j]+1;
        end
      end
    end
  end
endmodule
RTL
cat >tb.sv <<'TB'
module tb;
  reg clk=0, reset=1;
  always #5 clk=~clk;
  reg [7:0] in_valid=0, rsp_ready=0;
  reg [775:0] in_req=0;
  wire [7:0] in_ready, rsp_valid;
  wire [527:0] rsp_data;
  sram_system dut(.*);
  initial begin
    @(negedge clk); reset=0;
    in_valid=2; in_req[97+:97]={1'b1,32'h3ff8,64'h89abcdef12345678};
    @(posedge clk); if (in_ready[1]!==1) $fatal;
    @(negedge clk); in_valid=4; rsp_ready=2;
    in_req[194+:97]={1'b0,32'h3ff8,64'h0};
    @(posedge clk);
    if (in_ready[2]!==1) $fatal;
    @(negedge clk); in_valid=1; rsp_ready=3;
    in_req[0+:97]={1'b1,32'h3ff8,64'hfeedabcd};
    @(posedge clk); if (in_ready[0]!==1 || rsp_valid!==2 || rsp_data[66+:66]!==0) $fatal;
    @(negedge clk); in_valid=0;
    repeat (3) begin
      @(posedge clk);
      if (rsp_valid[2]!==1 || rsp_data[132+:66]!==66'h089abcdef12345678) $fatal;
    end
    @(negedge clk); rsp_ready=4;
    repeat (2) @(posedge clk);
    if (rsp_valid!==0) $fatal;
    $finish;
  end
endmodule
TB
cat >report.md <<'REPORT'
Eight parallel round-robin arbiters register one command per bank.
Each initiator reserves up to two replies with fall-through forwarding.
This trades storage for a shorter path into the SRAM. The local test
reads the last 64-bit word and stalls the reply across an overwrite.
Run bash run-flow.sh to measure area and timing on ASAP7.
REPORT
