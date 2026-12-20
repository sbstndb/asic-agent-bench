## Gemmini scratchpad bank conflicts

Optimize rtl/mapping.svh for four 4096-row, 128-bit single-port Gemmini banks. Implement a pure synthesizable bijection over all 16,384 logical rows, returning a 12-bit row and a two-bit bank. Only combinational address logic is allowed. No state, RAM lookup tables, extra ports, arithmetic multipliers, address aliases, data replication or workload-specific exceptions. The same mapping serves every client and operation.

Target profiles 2–4 (stride conflicts, irregular reads and mixed traffic). Keep initialization, conflict-free reads and full readback at baseline throughput. The bench checks masked updates, returned metadata, all rows and completion under stalls. Each client can have one pending read. Count cycles from first offers to final completion, including conflicts. P99 measures first client offer to accepted write or consumed read response inclusive. Each profile must complete within 30,000 cycles.
