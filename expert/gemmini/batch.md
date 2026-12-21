## Gemmini small-batch scheduling with two clients

Reduce elapsed cycles for two independent streams sharing a single weight-stationary INT8 mesh. Edit rtl/schedule.sv. Use one parameterized implementation at N=4 and N=16 with exactly one supplied IntMesh of that size. All products must come from this mesh. The baseline already overlaps consecutive jobs. You may change arbitration, flow control, buffering, lane alignment, pipelining and result tracking.

## Hardware budget

Each client has its own N-byte input and one result vector output per cycle. The mesh accepts at most one vector per cycle in total. Beyond the reference lane skew and output alignment, allow up to 2N input vectors and 4N result vectors of storage in total, including pipeline registers. Control and tags are separate. No extra multipliers, reusable weight cache, replicated array or external memory. The two clients may transfer concurrently through buffering.

## Stream contract

For each client s, accept vector_in[s] only on offer[s] and ready[s]. Ignore fields without an offer. Every job starts with N weight rows in order N−1 down to 0 with load high, then M activation rows in forward order with load low. M ranges from 1 through 64 and can change between jobs. Last is high only on the final activation. There is no separate length signal. Gaps may occur anywhere. A job may follow immediately without reset. Reset flushes both clients including buffered results.

Lane i occupies bits 8i through 8i+7 and holds a signed byte. Emit one result per accepted activation a in each client's original order. Column c is the exact sum over k of a[k] × weight[k,c] for that job, in signed bits 20c through 20c+19. Unused dimensions are zero padded. Never emit a result before its activation transfers or use weights from a different job.

Transfer a result only when result_valid[s] and result_ready[s] are both high. Keep the entire vector valid and stable while stalled. Do not wait for ready to assert valid. Clients may finish in either order. For example, a stalled result on client 0 does not prevent delivery to client 1. Neither client may starve under finite stalls.

## Workloads

Each timed profile runs 12 jobs per client within 10,000 cycles. A continuous offer may wait at most 1,024 cycles on these workloads. Count from the first cycle after reset, including gaps, loading and drain through the final accepted output. Host software, DMA and SRAM transfers are excluded.

Targets are M=1,2,4 and a mixed sequence with changing M from 1 through 16 (profiles 0–2 and 8). Profiles 3 and 4 use M=8 and 16. Profile 7 uses M=3 with padding. These profiles exercise independent input gaps and output stalls. Profiles 5 and 6 use continuous traffic with M=32 and 64 and require at least 97% throughput at both sizes. All nine N=16 profiles contribute to the overall mean. N=4 must satisfy correctness and regression limits without contributing score weight. An unscored reset interrupts a stream with blocked outputs.
