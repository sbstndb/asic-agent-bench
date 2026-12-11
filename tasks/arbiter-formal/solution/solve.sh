#!/usr/bin/env bash
set -eu
cd /workspace
cat > monitor.sv <<'SV'
module monitor(
  input clk, reset, ready,
  input [1:0] req, grant
);
  reg have_reset = 0;
  reg last_was_zero;
  always @(posedge clk) begin
    if (reset) begin
      have_reset <= 1;
      last_was_zero <= 0;
    end else if (ready && |grant) begin
      last_was_zero <= grant[0];
    end
  end

  always @* begin
    if (reset) assert (grant == 2'b00);
    if (!reset && have_reset) begin
      assert (grant != 2'b11);
      assert ((grant & ~req) == 0);
      assert ((grant != 0) == (req != 0));
      if (&req)
        assert (grant == (last_was_zero ? 2'b10 : 2'b01));
    end
  end
endmodule
SV
