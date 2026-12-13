# Benchmark expansion proposals

These are research ideas for a follow-up to the 48-task suite. Keep the
existing results comparable. The [specification](specs.md) governs the current
suite. Publish approved task briefs and figures in the online catalogue.

## First three pilots

1. **Optimize a working RV32IM core.** Keep the ISA, memory interface and
   memory latency fixed. Allow forwarding, prediction, pipeline changes,
   multi-cycle multiplication and prefetching. Compare retirement traces
   against an independent ISA simulator. Run identical hidden binaries with
   fixed inputs and check their outputs. For each program, divide post-route
   clock frequency by elapsed cycles and cell area to obtain executions per
   second per square millimetre. Report raw values and the geometric mean of
   per-program ratios to the starting core. Use the same timing corner and
   clock search procedure for every entry.
2. **Design a banked scratchpad.** Try 64 KiB across 16 SRAM banks, eight
   logical 64-bit read/write ports and backpressure. Fix SRAM port semantics,
   ordering and clock constraints. Leave address mapping, arbitration and
   queues open. Check data integrity and bounded service under stated
   downstream readiness assumptions. Measure useful throughput, P99 request
   latency, area including macros and achieved clock frequency separately on
   random, sequential, strided, conflicting, GEMM and convolution traffic.
   Verify that the target platform has suitable SRAM views before committing
   to physical grading.
3. **Replay a human pull request.** Start from the parent revision. Supply
   the original interface and a rewritten issue. Export a clean source tree
   without Git history or solution references. Keep the patch and regression
   tests outside the guest. Add independent hidden tests. Confirm that the
   starter fails and the human patch passes, then evaluate both human and
   agent changes under the same budgets for simulation and physical design.
   Record possible training contamination from public code.

## Candidate sources for integration tasks

| Public project | Candidate change | Estimated difficulty |
| --- | --- | --- |
| [PicoRV32](https://github.com/YosysHQ/picorv32) | Add a custom MAC instruction | Medium |
| [Ibex](https://github.com/lowRISC/ibex) | Optimize the multiplier and preserve regressions | Hard |
| [PULP AXI](https://github.com/pulp-platform/axi) | Extend an AXI adapter under backpressure | Hard |
| [verilog-axis](https://github.com/alexforencich/verilog-axis) | Repair an injected stream stall bug | Medium |
| [OpenTitan](https://github.com/lowRISC/opentitan) | Modify an isolated peripheral and register map | Hard |
| [Gemmini](https://github.com/ucb-bar/gemmini) | Change accelerator buffering | Very hard |

These are leads. Before adoption, check licensing, pin dependencies, measure
peak RAM and runtime, and cite the authors, papers, repository, commit and
PR where applicable. Label synthetic faults separately from historical bugs.

## Optimization and codesign

| Target | Optimize | Hold fixed |
| --- | --- | --- |
| Synchronous FIFO | Cell area | Depth, one transfer per cycle |
| 4×4×4 tensor core | Sustained GOPS/mm² | Precision, operation counting, minimum clock |
| 64-bit ALU | Achieved frequency | Area ceiling and latency |
| 32-way arbiter | Critical path delay | Fairness and bounded waiting |
| DMA | Useful bandwidth | Outstanding transaction limit |

For the tensor core, start with a simple correct implementation. Permit MAC
sharing, reduction trees, pipelining, buffering and control changes. Reuse
the existing advanced task if it covers the same trade-offs. Plot area versus
sustained throughput on ASAP7 and mark the Pareto frontier and reference.
Report latency, timing, routing violations and estimated dynamic power from
common switching traces when available.

**DMA, scratchpad and SystemC/TLM.** Improve an existing RTL DMA and
recalibrate its approximate timing model. Check transaction equivalence and
ordering first. Trial targets are at least 85% bandwidth utilization on
favorable traces, mean absolute relative timing error at most 5%, P95 at
most 15%, simulation speedup of at least 20× over RTL and area growth at
most 15%. Use disjoint calibration and evaluation traces. Calibrate every
threshold against measured reference runs before freezing the task.

## Progress and scoring

Require functional correctness and mandatory constraints before awarding
optimization credit. Preserve raw metrics. Normalize quality to a feasible
reference at 1.0, allow improvements above 1.0 and invert lower-is-better
ratios. Report infrastructure failures separately.

- Plot current and best valid quality against cumulative agent time, CPU
  time and API cost. Keep the final submission verdict separate.
- Record time to first valid solution, time to beat the reference, regressions
  and cost to reach each target. Mark unreached targets explicitly.
- Compare area under the best-quality curve at a common time budget. Start
  at zero, hold the last observed best value between samples and report
  sampling cadence. Never infer an earlier pass from a later evaluation.
- Archive source snapshots and logs. Deduplicate identical grading inputs
  and replay expensive physical checks sequentially outside the agent VM.
  Preserve original timestamps and distinguish ungraded points from failures.

Trajectory grading draws on Qingyao Yang, Tianrun Gou, Wendong Xu, Chenchen
Ding, Liang Chen, Kuan Li and Ngai Wong,
[IC-Atlas: Benchmarking AI Agents for Chip Design from Specifications to Physical Layout](https://arxiv.org/abs/2612.04375).

## Tentative allocation

| Primary family | New cases |
| --- | ---: |
| Microarchitecture | 5 |
| Physical design and PPA | 4 |
| Existing repository contributions | 6 |
| RTL/TLM codesign | 3 |
| Processor optimization | 2 |
| Advanced formal verification | 3 |
| Multi-constraint architecture exploration | 3 |
| **Total** | **26** |

Count each case once. This would bring the suite to 74 cases if all pilots
prove feasible. Retain the easy tasks to measure latency, cost and tool use
even when most models pass.
