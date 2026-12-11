#!/usr/bin/env bash
set -eu
cd /workspace
cat > tcm.v <<'RTL'
module tcm (
  input clk, reset,
  input [1:0] req, write,
  input [11:0] addr,
  input [63:0] wdata,
  output reg [1:0] ready, rsp,
  output reg [63:0] rdata
);
  reg [31:0] bank0 [0:15];
  reg [31:0] bank1 [0:15];
  reg [31:0] bank2 [0:15];
  reg [31:0] bank3 [0:15];
  reg [3:0] prefer_one;
  wire [1:0] bank_a = addr[1:0];
  wire [1:0] bank_b = addr[7:6];
  wire collision = &req && bank_a==bank_b;
  always @* begin
    ready = reset ? 0 : req;
    if (!reset && collision)
      ready = prefer_one[bank_a] ? 2'b10 : 2'b01;
  end
  integer m;
  always @(posedge clk) begin
    rsp <= 0;
    if (reset) prefer_one <= 0;
    else begin
      if (collision) prefer_one[bank_a] <= ready[0];
      for (m=0;m<2;m=m+1)
        if (ready[m]) begin
          if (write[m]) begin
            case (addr[m*6+:2])
              0: bank0[addr[m*6+2+:4]] <= wdata[m*32+:32];
              1: bank1[addr[m*6+2+:4]] <= wdata[m*32+:32];
              2: bank2[addr[m*6+2+:4]] <= wdata[m*32+:32];
              3: bank3[addr[m*6+2+:4]] <= wdata[m*32+:32];
            endcase
          end else begin
            rsp[m] <= 1;
            case (addr[m*6+:2])
              0: rdata[m*32+:32] <= bank0[addr[m*6+2+:4]];
              1: rdata[m*32+:32] <= bank1[addr[m*6+2+:4]];
              2: rdata[m*32+:32] <= bank2[addr[m*6+2+:4]];
              3: rdata[m*32+:32] <= bank3[addr[m*6+2+:4]];
            endcase
          end
        end
    end
  end
endmodule
RTL
