# Make a synchronous FIFO work at depth 3

Fix fifo.v for every WIDTH >= 1 and DEPTH >= 1. Keep the existing interface.
Reset is synchronous and clears occupancy. The FIFO accepts a push and a pop
in the same cycle, including when full, if the consumer pops that cycle.
There is no bypass while empty. The output must remain stable while valid and
blocked. Transactions occur on the rising clock edge.
