# Two-master banked TCM

Implement module tcm in tcm.v. Use four single-port banks of 16 words of 32 bits.
For a six-bit word address, bits [1:0] select the bank and bits [5:2] the row.

All ports other than clk and reset are named below. Master 0 occupies the low
bits and master 1 the high bits in every packed signal.

- Inputs: clk, synchronous active-high reset, req[1:0], write[1:0],
  addr[11:0], wdata[63:0].
- Outputs: ready[1:0], rsp[1:0], rdata[63:0].

Accept when req and ready are high at a rising edge. Read data and response
are valid after that edge for one cycle. Writes do not raise rsp. Accept up
to one request per bank per cycle. Accept both requests to distinct banks.
On same-bank collisions use per-bank round robin, with master 0 first after
reset. Update the round-robin preference when a collision is arbitrated.
Reset clears responses and arbitration state. Contents after reset are
unspecified until written. A stalled master holds its request and fields.
