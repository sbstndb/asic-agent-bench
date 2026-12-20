## Gemmini small-batch scheduling

Optimize rtl/schedule.sv, the stream controller around a fixed Gemmini weight-stationary INT8 mesh. Preserve a single N by N mesh, one N-byte input per cycle, a single output vector per cycle and exact signed arithmetic. No additional multipliers, weight cache, replicated array or extra memory ports. Keep the existing module interface. One implementation must work at N=4 and N=16. Results must come from the upstream mesh.

Every job offers N weight rows in reverse order followed by M activation rows. Input transfers on offer and ready. Load identifies weights. Last marks the final activation. The always-ready sink consumes one signed 20-bit result per column on result_valid. Preserve order and do not mix jobs. Handle gaps and zero-padded shapes.

Target M=1,2,4. Preserve at least 97% throughput for M=32 and 64. Both sizes must pass correctness and regression limits. Only N=16 contributes to the improvement factors. Each profile spans eight jobs from first offer through final result, within 10,000 cycles. Measurements exclude host, memory and DMA setup.
