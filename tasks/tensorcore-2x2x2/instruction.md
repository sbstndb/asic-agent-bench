# Tensor core 2×2×2 on ASAP7

Build a synthesizable Verilog module `tensor_core` in `tensor_core.v`.
For each transaction compute the four entries of C + A×B. A and B are
2×2 signed INT8 matrices and C is a 2×2 INT32 matrix. Accumulate modulo 2³².
Flatten matrices in row order with entry zero in the least significant bits.

Ports are `clk`, `reset`, `in_valid`, `in_ready`, `a[31:0]`, `b[31:0]`,
`c[127:0]`, `out_valid`, `out_ready`, `result[127:0]`.
Transfers occur at rising edges with both valid and ready asserted.
A synchronous active-high reset discards pending transactions. Hold a valid
result stable while stalled. Preserve transaction order. One outstanding
transaction is sufficient, and an isolated result must become valid within
32 cycles of acceptance.

Write and run verification. Supply an executable `run-flow.sh` that runs
synthesis and detailed routing on ASAP7 using the installed OpenROAD flow.
Deliver RTL, verification and flow sources.
