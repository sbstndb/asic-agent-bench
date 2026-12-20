## Gemmini scratchpad bank conflicts

Improve throughput across four single-port 4096 × 128-bit banks by changing the logical-to-physical address mapping in rtl/mapping.svh. Keep the map_addr function signature. You may change both the row and bank selection using any pure combinational permutation within the hardware budget. The mapping need not be linear or self-inverse.

## Address contract

The only input is the 14-bit logical row number. Return {row[11:0], bank[1:0]}. Every logical row must map to a distinct physical location over all 16,384 inputs. Use the same mapping for reads, writes and all clients. Byte lanes and write masks stay in their original order. You may use intermediate signals and constants. No sequential state, memory lookup table, arithmetic multiplier, client identity, replication or extra ports.

The adapter and SRAM are fixed. Four clients can each have one pending read. Each bank grants at most one access per cycle by round robin and advances priority on acceptance. A read completes when its response is consumed. A masked write completes on acceptance. Response stalls can delay further requests.

Example — Moving logical row 7 to bank 2, physical row 9 is legal if the complete mapping remains one-to-one. Choosing a different bank for a later read of row 7 is illegal even if a particular trace never observes the mismatch.

## Workloads

Target profiles 2–4 exercise aligned bank conflicts, stride-17 reads and mixed reads and masked writes. Profiles 0, 1 and 5 cover initialization, conflict-free reads and full readback. Each must retain 100% of reference throughput. All six profiles contribute to the overall mean.

Initialization and readback each cover 16,384 operations. Other profiles cover 2,048 each. Count from first offers to final completion, including conflicts, within 30,000 cycles per profile. P99 measures first client offer through completion. Conflict and stall counts are diagnostics.
