#!/usr/bin/env bash
set -eu
cd /workspace
cat > sram_ecc.sv <<'RTL'
module sram_ecc (
  input clk, reset, req, write, inject, scrub_enable,
  input [1:0] addr,
  input [7:0] wdata,
  input [12:0] mask,
  output reg rsp, corrected, uncorrectable,
  output reg [7:0] rdata
);
  reg [12:0] mem [0:3];
  reg [1:0] cursor;
  wire [12:0] code = mem[req ? addr : cursor];
  wire [3:0] syndrome = check_code(code);
  wire bad_overall = ^code;
  wire single_error = bad_overall && syndrome <= 12;
  wire double_error = !bad_overall && syndrome != 0;
  wire [12:0] fixed_code = code ^
    (single_error ? (13'b1 << (syndrome == 0 ? 12 : syndrome-1)) : 13'b0);

  function automatic [3:0] check_code(input [12:0] x);
    integer i, p;
    begin
      check_code=0;
      for (p=0;p<4;p=p+1)
        for (i=1;i<=12;i=i+1)
          if (i & (1<<p)) check_code[p]=check_code[p]^x[i-1];
    end
  endfunction

  function automatic [12:0] encode(input [7:0] d);
    reg [12:0] x;
    reg [3:0] parity;
    begin
      x=0;
      {x[11:8],x[6:4],x[2]}=d;
      parity=check_code(x);
      {x[7],x[3],x[1],x[0]}=parity;
      x[12]=^x[11:0];
      encode=x;
    end
  endfunction

  integer i;
  always @(posedge clk) begin
    rsp<=0; corrected<=0; uncorrectable<=0;
    if (reset) begin
      cursor<=0;
      rdata<=0;
      for (i=0;i<4;i=i+1) mem[i]<=0;
    end else if (req) begin
      if (write) mem[addr]<=encode(wdata);
      else if (inject) mem[addr]<=code^mask;
      else begin
        rsp<=1;
        rdata<={fixed_code[11:8],fixed_code[6:4],fixed_code[2]};
        corrected<=single_error;
        uncorrectable<=double_error;
      end
    end else if (scrub_enable) begin
      if (single_error) mem[cursor]<=fixed_code;
      cursor<=cursor+1'b1;
    end
  end
endmodule
RTL
cat > verification.md <<'DOC'
The test suite injects faults at each codeword bit, including overall parity,
and checks that host writes take priority while scrubbing is enabled.
DOC
