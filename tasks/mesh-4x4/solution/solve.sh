#!/bin/bash
set -eu
cd /workspace
cat >design.v <<'RTL'
module router(
  input clk, reset, input [3:0] node,
  input [4:0] in_valid, output reg [4:0] in_ready,
  input [199:0] in_flit,
  output reg [4:0] out_valid, input [4:0] out_ready,
  output reg [199:0] out_flit
);
// Ports L, N, E, S, W. Route horizontally before moving vertically.
function [2:0] route(input [3:0] d, input [3:0] here);
  if (d[1:0] != here[1:0]) route = d[1:0] > here[1:0] ? 2 : 4;
  else if (d[3:2] != here[3:2]) route = d[3:2] > here[3:2] ? 3 : 1;
  else route = 0;
endfunction

localparam N=5;
reg [N-1:0] eligible [0:N-1], grant [0:N-1];
reg [N-1:0] mask [0:N-1];
reg [N-1:0] masked;
integer i,o,j,k;
always @* begin
  in_ready = 0;
  for (o=0; o<N; o=o+1) begin
    for (i=0; i<N; i=i+1) begin
      eligible[o][i] = in_valid[i] && route(in_flit[40*i+32+:4],node)==o;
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
  end else begin
    for (j=0; j<N; j=j+1) begin
      if (out_valid[j] && out_ready[j]) begin
        out_valid[j] <= 0;
      end
      if (|grant[j]) begin
        mask[j] <= -(grant[j] << 1);
        out_valid[j] <= 1;
        for (k=0;k<N;k=k+1)
          if (grant[j][k])
            out_flit[40*j+:40] <= in_flit[40*k+:40];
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
  reg [3:0] node=5;
  reg [4:0] in_valid=0, out_ready=0;
  reg [199:0] in_flit=0;
  wire [4:0] in_ready, out_valid;
  wire [199:0] out_flit;
  router dut(.*);
  initial begin
    @(negedge clk); reset=0;
    in_valid=1; in_flit[39:0]=40'h5adeadbeef;
    @(posedge clk); if (in_ready[0]!==1) $fatal;
    @(negedge clk); in_valid=0;
    repeat (3) begin
      @(posedge clk);
      if (out_valid!==5'b00100 || out_flit[80+:40]!==40'h5adeadbeef) $fatal;
    end
    @(negedge clk); out_ready=4;
    repeat (2) @(posedge clk);
    if (out_valid!==0) $fatal;
    $finish;
  end
endmodule
TB
cat >report.md <<'REPORT'
A five-port XY router grants each empty output to one input and holds the flit in a register until accepted. The local test sends one diagonal packet through its X hop and stalls the east link.
The registered slot cannot refill on its departure edge. This simplifies backpressure at the cost of peak throughput. Use bash run-flow.sh to reproduce the ASAP7 report.
REPORT
