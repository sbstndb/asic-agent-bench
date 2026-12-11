# Dual-clock FIFO

Implement async_fifo.sv with module async_fifo, parameters WIDTH (default 8)
and ADDR (default 2, minimum 1). Depth is 2**ADDR. The write interface is
wclk, wreset, wvalid, wready and wdata[WIDTH-1:0]. The read interface is
rclk, rreset, rvalid, rready and rdata[WIDTH-1:0].

Transfers happen on the rising edge of the corresponding clock when both
valid and ready are high. Data must remain stable while valid and stalled.
A coordinated reset flushes the queue. Both resets are held until both
domains have observed at least two reset edges. Release can differ in time,
with no traffic until both resets are released. Outside reset the clocks can
independently pause and resume.

Use binary pointers locally and Gray-coded pointer crossings with two
destination-clock registering stages per direction. The payload is stored in
the FIFO memory. Keep the module synthesizable and supply a short verification
description and a command to exercise the block.
