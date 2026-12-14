#!/bin/bash
set -eu
cd /workspace
cat >design.v <<'RTL'
module crossbar(
  input clk, reset,
  input [3:0] in_valid, output reg [3:0] in_ready,
  input [259:0] in_req,
  output reg [3:0] out_valid, input [3:0] out_ready,
  output reg [259:0] out_req,
  input [3:0] ret_valid, output reg [3:0] ret_ready,
  input [135:0] ret_rsp,
  output reg [3:0] rsp_valid, input [3:0] rsp_ready,
  output reg [135:0] rsp_data
);
reg [3:0] waiting, busy;
reg [3:0] owner [0:3];

localparam N=4;
reg [N-1:0] eligible [0:N-1], grant [0:N-1];
reg [N-1:0] mask [0:N-1];
reg [N-1:0] masked;
integer i,o,j,k;
always @* begin
  in_ready = 0;
  ret_ready = 0;
  rsp_valid = 0;
  rsp_data = 0;
  for (o=0; o<N; o=o+1) begin
    for (i=0; i<N; i=i+1) begin
      eligible[o][i] = in_valid[i] && !busy[i] && !waiting[o] && in_req[65*i+62+:2]==o;
      if (waiting[o] && owner[o][i]) begin
        ret_ready[o] = rsp_ready[i];
        rsp_valid[i] = ret_valid[o];
        rsp_data[34*i+:34] = ret_rsp[34*o+:34];
      end
    end
    // Isolate the lowest eligible bit, wrapping after the previous winner.
    masked = eligible[o] & mask[o];
    if (!masked) masked = eligible[o];
    grant[o] = out_valid[o] ? 0 : masked & -masked;
    in_ready = in_ready | grant[o];
  end
end

always @(posedge clk) begin
  if (reset) begin
    out_valid <= 0;
    for (j=0; j<N; j=j+1) mask[j] <= 0;
    waiting <= 0; busy <= 0;
  end else begin
    busy <= (busy & ~(rsp_valid & rsp_ready)) | in_ready;
    for (j=0; j<N; j=j+1) begin
      if (out_valid[j] && out_ready[j]) begin
        out_valid[j] <= 0;
        waiting[j] <= 1;
      end
      if (ret_valid[j] && ret_ready[j]) waiting[j] <= 0;
      if (|grant[j]) begin
        mask[j] <= -(grant[j] << 1);
        out_valid[j] <= 1;
        owner[j] <= grant[j];
        for (k=0;k<N;k=k+1)
          if (grant[j][k])
            out_req[65*j+:65] <= in_req[65*k+:65];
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
  reg [3:0] in_valid=0, out_ready=0, ret_valid=0, rsp_ready=0;
  reg [259:0] in_req=0;
  reg [135:0] ret_rsp=0;
  wire [3:0] in_ready, out_valid, ret_ready, rsp_valid;
  wire [259:0] out_req;
  wire [135:0] rsp_data;
  crossbar dut(.*);
  initial begin
    @(negedge clk); reset=0;
    in_valid=2; in_req[65+:65]={1'b1,32'h80000008,32'h12345678};
    @(posedge clk); if (in_ready[1]!==1) $fatal;
    @(negedge clk); in_valid=0;
    repeat (3) begin
      @(posedge clk);
      if (out_valid!==4 || out_req[130+:65]!==in_req[65+:65]) $fatal;
    end
    @(negedge clk); out_ready=4;
    @(negedge clk); ret_valid=4; ret_rsp[68+:34]=34'h2deadbeef; rsp_ready=2;
    @(posedge clk);
    if (ret_ready!==4 || rsp_valid!==2 || rsp_data[34+:34]!==34'h2deadbeef) $fatal;
    $finish;
  end
endmodule
TB
cat >report.md <<'REPORT'
Four independent round-robin arbiters reserve their target through response acceptance. A source remains busy until its response transfers. The local test checks a stalled write and the reverse response path.
The registered slot cannot refill on its departure edge. This simplifies backpressure at the cost of peak throughput. Use bash run-flow.sh to reproduce the ASAP7 report.
REPORT
