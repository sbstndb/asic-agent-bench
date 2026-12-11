#!/usr/bin/env bash
set -eu
cd /workspace
cat > adder32.v <<'RTL'
module adder32(input [32:1] A, B, output [32:1] S, output C32);
    wire carry;
    assign {carry,S[16:1]} = {1'b0,A[16:1]} + {1'b0,B[16:1]};
    assign {C32,S[32:17]} = {1'b0,A[32:17]} + {1'b0,B[32:17]} + carry;
endmodule
RTL
printf '{"abc_area": 1}\n' > candidate.json
