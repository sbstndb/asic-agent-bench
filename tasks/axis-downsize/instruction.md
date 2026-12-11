# Build an AXI-Stream 64-to-32 downsizer

Implement the Verilog module `axis_downsize` in `axis_downsize.v`. An input
transfer occurs on a rising edge when `s_tvalid` and `s_tready` are both high.
An output transfer uses `m_tvalid` and `m_tready` in the same way.

Split each accepted input beat into a low 32-bit half followed by a high
32-bit half. Each half carries its corresponding four bits of `s_tkeep`,
where bit zero qualifies the least significant byte. Suppress any half
whose keep mask is zero. When `s_tlast` is high, mark the final emitted
half with `m_tlast`. If both halves have a zero keep mask and `s_tlast`
is high, emit one zero-keep beat with `m_tlast` high to preserve the
packet boundary. Discard a zero-keep input beat with `s_tlast` low.
Preserve the positions and values of qualified bytes within each half.
Unqualified byte values are unspecified.

Keep `m_tvalid`, `m_tdata`, `m_tkeep` and `m_tlast` stable while an output
beat waits for readiness. Allow the source to present a new beat on the
cycle after each acceptance. Preserve order under arbitrary backpressure.
With output ready and no further input, any buffered output must drain
within eight cycles. No minimum sustained throughput is required.

Reset is synchronous and active high. It discards all pending data and
clears output valid before the next cycle. Preserve the provided port
names, directions and widths. Deliver synthesizable RTL and run a
simulation that exercises packet endings and backpressure.
