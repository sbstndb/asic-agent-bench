# ASIC Agent Bench specification

## Objective

Build a GitHub benchmark for agentic chip development. Evaluate models on
Verilog and SystemVerilog RTL design, verification, debugging, EDA scripting,
ASIC integration, and physical optimization. Each agent receives a task brief
and a starting state, explores the repository, uses the environment, and
delivers a result the grader can verify.

Combine original specification-driven tasks with tasks based on public
repositories at pinned revisions. Refine briefs and difficulty levels over
time. Use reference solutions and existing human work to calibrate tasks
where they meet the contract, without recruiting additional human baselines.

## VMs and tools

- Run each session in an **x86-64 Linux VM**. The harness and agent have the
  privileges they need in the guest, including terminal access and the
  ability to install tools.
- Use one read-only base disk for all task families, including SystemC/TLM
  and Lean 4 with CaDiCaL. Task-specific containers share that VM base.
- Preinstall RTL simulators, **Yosys, OpenROAD, and ASAP7** in a reproducible
  base image. ASAP7 is the first physical design target. Also support
  **SKY130** for suitable tasks and baselines.
- Start each run with a fresh writable disk. Discard work files, sessions,
  caches, packages, and logs from the previous run. Retain traces on the
  controller for analysis.
- Make RAM, vCPUs, and EDA thread counts configurable. Account for the host's
  current limit of about **22 GB**. The proposed starting profile uses
  16 GiB of guest RAM and one run at a time.
- Record the versions of the system, tools, libraries, and PDK. Pin the
  reference parameters needed for physical comparisons.

## Harnesses

Use **Harbor** to orchestrate tasks. Integrate and document the following
four harnesses, including model, authentication, permissions, and trace
settings.

| Harness | Planned model access |
|---|---|
| Claude Code | Claude via Anthropic |
| Codex CLI | OpenAI models |
| OpenCode | OpenRouter |
| Pi | OpenRouter or a configured provider |

The harness–model pair is the unit of comparison. Record the CLI version,
the model, the provider, and available settings. Compare harnesses using
the same model and provider where possible. Runs require no human
intervention once started.

## Catalogue

Include **very easy, easy, medium, hard, and very hard** tasks. Calibrate
difficulty after the first runs. Maintain a set of microtasks for comparing
time, cost, and turn count on simple fixes.

| Family | Planned or candidate tasks |
|---|---|
| SystemC / TLM-2.0 | Cover very easy through hard tasks in repair, extension, integration, peripheral modeling, simulation optimization, mutation testing, protocol checking, RTL co-simulation, memory timing calibration and strided DMA under contention. Co-design tasks require changing both TLM and RTL and checking each against an independent reference. Pin the source revision and credit the original fix for reduced historical cases. Use independent C++ drivers and report simulated time separately from agent execution time. |
| RTL microtasks | Sign extension, modulo counter, ready/valid stability, FIFO pointer wrap |
| Verification microtasks | Signed overflow, final AXI-Stream byte, mid-transaction reset, FIFO assertion |
| Tooling microtasks | Yosys top module, source ordering, JSON OpenROAD reports, incomplete CI reports |
| Design for test | Scan-chain insertion, shift and capture, detection of injected stuck-at mutations |
| Formal verification | Combinational equivalence, shortest counterexamples, inductive FIFO refinement, arbiter mutation checks and Lean 4 proofs of saturation, barrel shifting, Booth recoding and pipeline refinement. Distinguish bounded evidence from an unbounded proof. |
| Transport components | Synchronous and asynchronous FIFOs, AXI-Stream converter with TKEEP and TLAST, AXI bridge with bursts and outstanding transactions |
| Memory components | Multibank TCM or scratchpad with conflicts and arbitration, SRAM with ECC and scrubbing, physical integration of four 256×32 SRAM abstracts |
| ASIC flow | Synthesis diagnosis, SDC repair, metric collection, and run comparison |
| Optimization | Budgeted PPA exploration starting from an existing design. The agent chooses when to use a fast stage and when to run full routing. |

### Interconnect design

The [SRAM crossbar](docs/tasks/crossbar-4x4.html) and [XY mesh](docs/tasks/mesh-4x4.html)
use a common traffic protocol for measurement. Start the latency clock at the
first offer and include backpressure. Check integrity, service bounds and
hotspot fairness before ranking qualified designs by routed standard-cell
area. Route the crossbar at 1 GHz (1,000 ps period, 250 ps I/O delays) with four fixed ASAP7 256×32 single-port SRAM abstracts.
Interleave consecutive words across banks and score only the standard cells.
Require four requests, four commands and four replies per cycle (16 GB/s)
for 2,048 cycles after 32 warm-up cycles without bank conflicts. Check fixed
and rotating mappings and full utilization of a single contended bank.
Keep earlier single-outstanding results separate from the full-rate task.
Measure the mesh as one physical router
plus a functional network of sixteen instances. Keep results separate by
task. The [example matrix](configs/fabrics.example.toml) runs both profiles
sequentially with one attempt per task.

The [8×8 variant](docs/tasks/crossbar-8x8.html) doubles both port count and
word width. Each bank combines two 256×32 ASAP7 memory abstracts. Sustain
eight 64-bit transfers per cycle (64 GB/s at 1 GHz) for 2,048 cycles after
32 warm-up cycles in each conflict-free profile. Score standard cells only
and compare this variant separately from the 4×4. Use the dedicated
[8×8 matrix](configs/crossbar-8x8.example.toml) for serial trials.

Version 1.1 requires extracted setup and hold closure at both SS and FF
with the same layout, SRAM abstract and parasitics. Apply the interface
budgets in the public brief and reject incomplete timing constraints,
transition, capacitance and routing violations. The v1.0 implementation
is a functional baseline only. Keep its area out of v1.1 scoring.

### Tensor cores

- **2×2×2 on ASAP7** is the reference task for the full flow. Start from an
  almost empty repository. Deliver RTL, verification, synthesis, and
  place-and-route scripts. The starting contract specifies signed INT8
  inputs, INT32 accumulators, packing order, reset, and ready/valid handshakes.
- **4×4×4** is the initial very-hard variant. Start with **INT8 and FP8 E4M3**, with a mode
  per tile, overlapping transactions, and backpressure. Define floating-point
  accumulation and rounding. Calibrate throughput and area against a measured baseline.
  Version 1.1 adds an unstalled stream replay, sustained throughput per routed cell area and optional C++ transaction timing predictions. Preserve the stalled workload for comparison.
- Possible variants include INT16 and FP16, more outstanding transactions,
  lower input bandwidth, or area optimization at fixed throughput and timing.

### Small 32-bit processor

The [functional design task](docs/tasks/rv32-mini.html) starts from a port
skeleton. The [area optimization variant](docs/tasks/rv32-mini-ppa.html) reuses the
contract and starts from the measured multicycle reference.

- Instruction subset: `ADD`, `SUB`, `ADDI`, `AND`, `OR`, `XOR`, `LW`,
  `SW`, `BEQ`, `BNE`, and `JAL`. The testbench supplies legal programs with
  aligned instruction and word accesses. Synchronous reset starts at PC zero
  with zeroed architectural registers. Register `x0` always reads as zero.
- Provide separate instruction and data ports with ready/valid request and
  response channels. One outstanding transaction per port is sufficient.
  Each response can arrive as early as the cycle following its request
  handshake. Stores receive an acknowledgement. Valid and payload stay
  stable under backpressure. Reset discards pending transactions on both sides.
- Retire each instruction once and in program order. The retirement record
  includes the instruction PC and word, register write enable, destination and
  value, and store enable, address and value. Retire a store only after its
  acknowledgement. The program ends by acknowledging and retiring a store
  to a reserved address.
- Keep the number of stages, execution latency, resource sharing, register-file
  organization, and fetch/execute overlap open. Publish a short example program
  and a timing diagram for the two memory channels.
- The independent grader compares the retirement stream and committed memory
  writes to an instruction interpreter. It checks memory handshakes and
  liveness. Measure cycles from reset release to the terminating retirement
  under both fast and delayed memory, using the same programs and response
  schedules for each submission. Keep grading programs and thresholds private.
- For the physical optimization variant, qualify correctness and post-route
  timing before comparing standard-cell area. Fix the ASAP7 flow, timing
  constraints, and cycle budget using the measured reference. Report program
  cycles separately from agent wall time, CPU time, and provider cost.

The [public CPU oracle example](examples/cpu/README.md) uses Sail RISC-V
0.17.1 to generate expected instruction and memory effects offline. The
memory-delay schedule and cycle count belong to the RTL testbench.

## Publishing test cases

Publish canonical task descriptions on GitHub Pages. Each description presents
the problem, engineering constraints, metrics, and how they are collected.
Technical diagrams show signals, fields, or measurement steps. Reserve plots
for measured result trajectories. Generate Harbor instructions from the public
section of the task description.

### What the agent may change

Write the brief as an interface contract. Specify the editable boundary,
legal inputs, ordering and progress guarantees, observable outputs, resource
budget and deliverables. Explain which constraints protect compatibility,
fair comparison or the intended skill. Leave other implementation choices
open. Include a small example at an ambiguous boundary and describe at least
one legitimate design choice without prescribing a solution.

Separate functional validity, performance goals and diagnostic metrics.
For each optimization goal specify the unit, direction, measurement interval,
baseline, protected workloads and permitted trade-offs. Disclose required
engineering limits. A hidden workload can exercise a public requirement
but must never introduce a new obligation.

Before freezing a task, replay the unchanged design and a distinct legal
implementation, then deliberately violate a boundary to check rejection.
If the unchanged design is intentionally broken, document the expected
failure. Audit each rejection against the written contract. Version changes
to the contract or verifier separately from past runs.

## Independent validation

The agent receives the design contract, engineering constraints, and expected
deliverables. It writes its own verification and can use tool reports.
**Official grading logic, private assertions, vectors, holdouts and blind
scoring thresholds stay outside the agent environment and brief.** Public
development pilots can expose a practice harness and its regression limits.
Label their results separately from blind scores.

After the session, the grader evaluates submitted sources and artifacts from
an independent state. Recompute physical metrics with the task's platform,
reference configuration, and constraints. For optimization tasks, establish
functional correctness and physical validity before qualifying an improvement.
For verification tasks, run the submitted test against the correct version
and the specified faulty versions.

Publish reusable tasks and sources on GitHub, prioritizing public projects.
Development tests and public references enable public replay. Keep the
criteria for blind campaigns on the grader side, outside agent access during
sessions.

## Budgets, traces, and trajectories

- Start with **generous wall-time budgets**, configurable per task. Also set
  a cumulative CPU-time limit for selected tasks, including PPA sweeps.
  Interrupted builds consume the budget. Measure grader cost separately.
- Record agent termination separately from the design verdict. When the
  agent reaches its time limit, grade the final workspace captured at cutoff.
  Count a pass only if the independent grader validates that submission.
  Retain the timeout and flag incomplete logs or costs. A passing checkpoint
  alone cannot establish a final pass.
- Record the final verdict, total elapsed time, and time to the first
  validated checkpoint. Collect provider cost, input/output/cache tokens,
  model requests, the native turn counter, tool calls, and EDA flow launches
  where available. Identify estimated costs and unavailable measurements.
- For selected tasks, capture multiple versions of the design. The grader
  replays them after the session. Show the **complete evaluated trajectory**,
  including invalid checkpoints, the best validated result so far at each
  budget, and the final outcome.
- Use wall time and, where applicable, **cumulative CPU time** as plot axes.
  Replay more checkpoints for small cases and use a common replay cadence for
  expensive flows.
- For staged Lean missions, replay every observed source change and explicit
  submission. Report the verified theorem prefix, best observed prefix,
  regressions, elapsed time, guest CPU and available inference spend.
  Keep verifier time and peak resident memory separate. Require the complete
  proof for a pass. Never infer a pass from a partial milestone.
- For PPA sweeps, compare at a common budget and record the number and duration
  of full routing runs. Let agents allocate their budget across diagnostics,
  exploration, and full builds.

## Auditing attempts

Retain final code, explicit submissions, and periodically captured versions
on the controller, with timestamps and digests. Keep available harness
traces, tool calls and responses, execution logs, and grader reports. A run
index must link these records for manual inspection or reevaluation. Export
only measurements approved for public release.

## Attribution and provenance

Cite **Qingyao Yang, Tianrun Gou, Wendong Xu, Chenchen Ding, Liang Chen,
Kuan Li, and Ngai Wong**, *IC-Atlas: Benchmarking AI Agents for Chip Design
from Specifications to Physical Layout*, arXiv:2612.04375. Its protocol
informs independent grading and progress curves. The suite combines original
cases and tasks based on public projects.

For each adaptation, document the associated paper, source repository,
revision, license, and changes. Track each task's origin and validation status.

- [IC-Atlas](https://arxiv.org/abs/2612.04375)
- [Harbor](https://github.com/harbor-framework/harbor)
- [OpenROAD Flow Scripts](https://github.com/The-OpenROAD-Project/OpenROAD-flow-scripts)
- [PostEDA-Bench](https://github.com/pengjas/posteda-bench)
- [CVDP](https://github.com/NVlabs/cvdp_benchmark)
- [PULP common_cells](https://github.com/pulp-platform/common_cells)
- [PULP AXI](https://github.com/pulp-platform/axi)
- [OpenTitan](https://github.com/lowRISC/opentitan)

## Optimization on existing projects

The [experimental suite](expert/README.md) starts from working pinned projects.
Use original improvement objectives and preserve existing capabilities. Keep
the complete project available to the agent in a fresh VM without repository
history, private inputs or network access to upstream answers. Compile and
measure each frozen submission independently on the controller. Never combine
the best metrics from different checkpoints. Separate development fixtures,
private validation and a final holdout. Check individual workloads, families,
non-target performance, memory traffic, latency tails and physical resources
before ranking. Retain per-case values and publish regressions alongside gains.

Keep experimental results outside existing scores. Promotion requires a
reproducible baseline, a feasible improvement within budget, negative controls,
private functional coverage and post-route qualification in the benchmark VM.

### Gemmini V3 comparison

Freeze one campaign plan before any model runs. Use the same public input
and 20 private seeds for all candidates. Publish the plan digest and keep
the inputs outside the VM. Changing the plan or task revision starts a
new comparison. Pool latency observations within a profile before computing
private p99. Preserve the mean and worst-seed checks specified in the shared
contract. Report functional validity independently from optimization gains.
The two-client scheduler has a different interface and baseline from the
single-client pilots. Keep those results separate.
