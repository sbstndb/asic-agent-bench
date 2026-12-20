## Gemmini DMA beat assembly

Optimize rtl/dma.sv, the Chisel-generated BeatMerger from Gemmini. Reduce cycles on profiles 1–4 (shifted, offset, accumulator and mixed transfers) while retaining aligned performance. Preserve the 128-bit input stream, 16-byte scratchpad and 64-byte accumulator rows, 64-byte maximum transaction, one outstanding descriptor and 64 bytes of payload buffering. Do not add a second descriptor slot or widen the transport.

Consume every input beat including padding. Preserve selected byte values, active-row mask, row address and stride, accumulator flags, ordering and exactly one last output per descriptor. Ignore lanes outside the selected row width. Backpressure may interrupt both streams. Descriptor and first beat may be accepted together. Each profile measures 256 descriptors from first offer through input and output drain. Latency is first descriptor offer through last accepted output inclusive. The deadline is 20,000 cycles.
