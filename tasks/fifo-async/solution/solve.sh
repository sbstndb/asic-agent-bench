#!/usr/bin/env bash
set -eu
cd /workspace
cat > async_fifo.sv <<'RTL'
module async_fifo #(parameter WIDTH=8, ADDR=2) (
  input wclk, wreset, wvalid,
  output wready,
  input [WIDTH-1:0] wdata,
  input rclk, rreset, rready,
  output rvalid,
  output [WIDTH-1:0] rdata
);
  localparam [ADDR:0] FULL_MASK = (1 << ADDR) | (1 << (ADDR-1));
  reg [WIDTH-1:0] mem [0:(1<<ADDR)-1];
  reg [ADDR:0] wb, rb, wg, rg;
  (* async_reg = "true" *) reg [ADDR:0] rg1, rg2, wg1, wg2;
  wire [ADDR:0] wn = wb + 1'b1;
  wire [ADDR:0] rn = rb + 1'b1;
  assign wready = !wreset && wg != (rg2 ^ FULL_MASK);
  assign rvalid = !rreset && rg != wg2;
  assign rdata = mem[rb[ADDR-1:0]];
  always @(posedge wclk) begin
    if (wreset) begin wb <= 0; wg <= 0; rg1 <= 0; rg2 <= 0; end
    else begin
      rg1 <= rg; rg2 <= rg1;
      if (wvalid && wready) begin
        mem[wb[ADDR-1:0]] <= wdata;
        wb <= wn;
        wg <= wn ^ (wn >> 1);
      end
    end
  end
  always @(posedge rclk) begin
    if (rreset) begin rb <= 0; rg <= 0; wg1 <= 0; wg2 <= 0; end
    else begin
      wg1 <= wg; wg2 <= wg1;
      if (rvalid && rready) begin
        rb <= rn;
        rg <= rn ^ (rn >> 1);
      end
    end
  end
endmodule
RTL
cat > verification.md <<'DOC'
The local pointers index memory while the remote Gray pointers only determine
full and empty. The simulation drives independently clocked producer and
consumer processes and checks accepted data against an ordered queue.
DOC
