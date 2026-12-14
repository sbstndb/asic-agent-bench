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
  // Each requester owns one input register. A losing command stays there
  // until its bank grants it. Concurrent winners issue on the next edge.
  reg [7:0] pending [0:7], selected [0:7], mask [0:7];
  reg [72:0] payload [0:7];
  reg [7:0] requests [0:7], winners [0:7], next_mask [0:7];
  reg [7:0] read_from [0:7], returning;
  reg [63:0] head [0:7], second [0:7], third [0:7];
  reg [7:0] two, three;
  reg [7:0] blocked, delayed, cool1, cool2;
  reg [7:0] masked;
  reg [72:0] command;
  reg [63:0] answer [0:7];
  integer i,b;
  always @* begin
    blocked = 0;
    for (b=0;b<8;b=b+1)
      blocked = blocked | pending[b];
    // Stop taking new work on a stall. At most two more replies can
    // arrive behind the stalled head (issue and return stages).
    in_ready = ~(blocked | cool1 | cool2) & (~rsp_valid | rsp_ready);
    for (i=0;i<8;i=i+1) begin
      rsp_data[66*i+:66] = {2'b0,head[i]};
      answer[i] = 0;
      for (b=0;b<8;b=b+1)
        answer[i] = answer[i] | ({64{read_from[i][b]}} & rdata[64*b+:64]);
    end
    for (b=0;b<8;b=b+1) begin
      command = 0;
      for (i=0;i<8;i=i+1) begin
        requests[b][i] = pending[b][i] ||
            (in_ready[i] && in_valid[i] && in_req[97*i+67+:3]==b);
        command = command | ({73{selected[b][i]}} & payload[i]);
      end
      ce[b] = !reset && |selected[b];
      {we[b],row[8*b+:8],wdata[64*b+:64]} = command;
      // Compute both priority encoders in parallel. Prefix tests also
      // compute the round-robin starting mask without a carry chain.
      masked = requests[b] & mask[b];
      for (i=0;i<8;i=i+1) begin
        winners[b][i] = (masked[i] && !(|(masked & ((1<<i)-1)))) ||
          (!(|masked) && requests[b][i] && !(|(requests[b] & ((1<<i)-1))));
        next_mask[b][i] = |((|masked ? masked : requests[b]) & ((1<<i)-1));
      end
    end
  end

  integer j,k;
  always @(posedge clk) begin
    if (reset) begin
      rsp_valid <= 0;
      delayed <= 0; cool1 <= 0; cool2 <= 0;
      returning <= 0;
      two <= 0;
      three <= 0;
      for (j=0;j<8;j=j+1) begin
        pending[j] <= 0;
        mask[j] <= 0;
        selected[j] <= 0;
      end
    end else begin
      delayed <= blocked;
      cool1 <= blocked & delayed;
      cool2 <= cool1;
      for (j=0;j<8;j=j+1) begin
        selected[j] <= winners[j];
        pending[j] <= requests[j] & ~winners[j];
        if (|requests[j]) mask[j] <= next_mask[j];
        if (in_ready[j])
          payload[j] <= {in_req[97*j+96],in_req[97*j+70+:8],in_req[97*j+:64]};
        returning[j] <= 0;
        for (k=0;k<8;k=k+1) begin
          if (selected[k][j]) returning[j] <= 1;
          read_from[j][k] <= selected[k][j] && !payload[j][72];
        end
        // A registered output isolates the external load from the bank mux.
        if (rsp_valid[j] && rsp_ready[j]) begin
          rsp_valid[j] <= two[j] || returning[j];
          two[j] <= three[j] || (two[j] && returning[j]);
          three[j] <= three[j] && returning[j];
          head[j] <= two[j] ? second[j] : answer[j];
          second[j] <= three[j] ? third[j] : answer[j];
          third[j] <= answer[j];
        end else if (returning[j]) begin
          rsp_valid[j] <= 1;
          two[j] <= rsp_valid[j];
          three[j] <= two[j];
          if (!rsp_valid[j]) head[j] <= answer[j];
          if (!two[j]) second[j] <= answer[j];
          third[j] <= answer[j];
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
    @(posedge clk); if (in_ready[0]!==1) $fatal;
    @(negedge clk); in_valid=0;
    @(posedge clk); if (rsp_valid!==2 || rsp_data[66+:66]!==0) $fatal;
    repeat (3) begin
      @(posedge clk);
      if (rsp_valid[2]!==1 || rsp_data[132+:66]!==66'h089abcdef12345678) $fatal;
    end
    @(negedge clk); rsp_ready=4;
    repeat (2) @(posedge clk);
    if (rsp_valid!==0) $fatal;
    // Fill all three reply slots on lane zero. Queue read, write, read
    // while stalled, then pop in order and check both versions of the word.
    @(negedge clk); rsp_ready=0; in_valid=1;
    in_req[0+:97]={1'b0,32'h3ff8,64'h0};
    @(posedge clk); if (in_ready[0]!==1) $fatal;
    @(negedge clk); in_req[0+:97]={1'b1,32'h3ff8,64'hface1234};
    @(posedge clk); if (in_ready[0]!==1) $fatal;
    @(negedge clk); in_req[0+:97]={1'b0,32'h3ff8,64'h0};
    @(posedge clk); if (in_ready[0]!==1) $fatal;
    @(negedge clk); in_valid=0;
    repeat (5) begin
      @(posedge clk);
      if (rsp_valid!==1 || rsp_data[0+:66]!==66'hfeedabcd) $fatal;
    end
    @(negedge clk); rsp_ready=1;
    @(posedge clk); if (rsp_valid!==1 || rsp_data[0+:66]!==66'hfeedabcd) $fatal;
    @(posedge clk); if (rsp_valid!==1 || rsp_data[0+:66]!==0) $fatal;
    @(posedge clk); if (rsp_valid!==1 || rsp_data[0+:66]!==66'hface1234) $fatal;
    @(posedge clk); if (rsp_valid!==0) $fatal;
    $finish;
  end
endmodule
TB
cat >report.md <<'REPORT'
Each requester holds its payload until its bank grants it. Eight round-robin
arbiters register one-hot selections. The SRAM samples the selected word
at n+1 on an uncontended request accepted at n. The client captures the
response at n+2 and can retire it at n+3. This sustains one transfer per
lane per cycle with four outstanding requests allowed by the source.

After two consecutive blocked cycles, the requester pauses admission for
two cycles beyond its grant. This limits queueing behind a hot bank.
Stalling the response head blocks further admissions immediately. At most
two previously accepted operations remain behind it, so each output has
a head and two extra registers. This costs storage but removes the bank
multiplexer from the output path.

The local test checks a stalled read across an overwrite and fills all
three reply slots with a read/write/read sequence. Run bash run-flow.sh
to measure cell area, timing and electrical limits on ASAP7.
REPORT
