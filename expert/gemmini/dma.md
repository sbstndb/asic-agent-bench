## Gemmini DMA beat assembly

Reduce the time to unpack DMA responses into local memory rows. Edit rtl/dma.sv only. Keep the BeatMerger ports. You may redesign the alignment logic, control, buffer organization and pipeline. Use at most 64 bytes of payload storage across all stages, plus descriptor and control state. Preserve one descriptor in flight and the 128-bit input. No second request queue.

## Transfer contract

Request, beat and output channels each transfer on valid and ready. Inputs are ordered. Accept no beat before its descriptor. The first beat may transfer with the request or later. The first output may transfer from the next cycle onward. A descriptor retires when both its last output and all input beats including padding have transferred. A new descriptor may transfer on that retirement edge. Reset discards pending work.

A request spans 2^lg_len_req bytes, with lg_len_req in {4,5,6}. Concatenate beats in order, least significant byte first. Skip shift bytes and copy bytes_to_read consecutive bytes. The count is positive and shift plus count fits the transfer. No output byte may depend on future input.

Row width W is 64 bytes when has_acc_bitwidth is set and 16 otherwise. Preserve is_acc, accumulate and has_acc_bitwidth independently. An accumulator destination can receive a narrow row. For payload byte j starting at zero, let t = spad_row_offset + j. Emit it at lane t mod W of row floor(t/W). The offset is less than W. Row r goes to addr + r × block_stride in row units, within the destination address range. Emit each touched row once in order. Assert the mask exactly on copied lanes within W and last only on the final row. Unmasked data and lanes beyond W are ignored.

Example — A narrow row starting at offset 14 with five useful bytes writes lanes 14–15, then lanes 0–2 at the next stride. Only the second row has last set.

## Workloads

Target profiles 1–4 cover shifts, destination offsets, wide rows and mixed traffic. Aligned profile 0 contributes to the overall mean and uses the common throughput floor. Each timed profile runs 256 descriptors from first offer until both streams drain, within 20,000 cycles. P99 runs from first descriptor offer through its last accepted output.

A separate correctness check covers narrow accumulator writes and does not affect the speed ratios.
