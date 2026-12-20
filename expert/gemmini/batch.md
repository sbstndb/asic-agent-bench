## Gemmini small-batch scheduling

Reduce elapsed cycles for streams of small INT8 matrix products. Edit rtl/schedule.sv. Use one parameterized implementation at N=4 and N=16 with exactly one supplied IntMesh of that size. All products must come from this mesh. You may change flow control, overlap between jobs, lane alignment, pipelining and result tracking. Temporary pipeline registers are allowed. Keep one N-byte input and at most one result vector per cycle. No additional multipliers, reusable weight cache, replicated array or extra memory ports.

## Stream contract

Accept an input only on offer and ready. Ignore the input fields when offer is low. Every job starts with N weight rows in order N−1 down to 0 with load high, then M activation rows in forward order with load low. M ranges from 1 through 64 and can change between jobs. Last is high only on the final activation. There is no separate length signal. Gaps may occur anywhere. A job may follow immediately without reset. Reset flushes pending work.

Input lane i occupies bits 8i through 8i+7 and holds a signed byte. For each accepted activation a, emit exactly one result vector in order. Column c is the exact sum over k of a[k] × weight[k,c] for that job, in signed bits 20c through 20c+19. Unused dimensions are zero padded. The sink consumes every result_valid cycle. Never emit a result before its activation transfers or use weights from a different job.

Example — A one-row job has both low load and high last on its only activation. The next offered vector may be a weight of the following job. You control when to accept it.

## Workloads

Each timed profile runs eight jobs within 10,000 cycles. Count from the first cycle after reset, including initial gaps, weight loading and final result drain. Host software, DMA and SRAM transfers are excluded.

Target profiles 0–2 use M=1,2,4. Profiles 3–6 use M=8,16,32,64. Profiles 7 and 8 use M=3 with padding or input gaps respectively. Preserve at least 97% throughput at M=32 and 64 at both sizes. All nine profiles at N=16 contribute to the overall mean. N=4 must meet the same correctness and regression limits and carries no score weight.

An additional mixed-length stream must complete correctly within 10,000 cycles. Its cycles do not affect the speed ratios.
