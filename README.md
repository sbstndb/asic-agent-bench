<p align="center">
  <img src="assets/logo.png" width="88" alt="">
</p>
<h1 align="center">ASIC Agent Bench</h1>
<p align="center">
  A benchmark for AI agents working on chip design, from SystemC models and RTL to formal proofs and routed layouts.
</p>
<p align="center">
  <a href="https://sbstndb.github.io/asic-agent-bench/docs/#resultats"><strong>Leaderboard</strong></a> ·
  <a href="https://sbstndb.github.io/asic-agent-bench/docs/#compare">Compare models</a> ·
  <a href="https://sbstndb.github.io/asic-agent-bench/docs/#matrix">Task matrix</a> ·
  <a href="https://sbstndb.github.io/asic-agent-bench/docs/#catalogue">Task catalogue</a> ·
  <a href="https://sbstndb.github.io/asic-agent-bench/docs/experiments.html">Experimental suite</a> ·
  <a href="RUNNING.md">Run a campaign</a>
</p>

## Same specification, different silicon

Two agents designed a signed INT8 2×2×2 tensor core. Both submissions passed the
independent grader. How much area and wiring did each design need?

[![ASAP7 routes at the same scale. Astra on the left has a smaller footprint than Inkling on the right. Both scale bars represent 10 micrometres.](assets/tensorcore-comparison.png)](https://sbstndb.github.io/asic-agent-bench/docs/routes.html?v=3&task=tensorcore-2x2x2&a=astra63-low-pilot-v1&b=inkling-through-medium-v1)

| Post-route measurement | Astra 6.3 Low · left | Inkling 2 Mini · right |
| :--- | ---: | ---: |
| Standard-cell area | 243.588 µm² | 703.718 µm² |
| Wire length | 4,988 µm | 15,563 µm |
| Setup slack | +895.93 ps | +1,089.36 ps |
| Routing DRC errors | 0 | 0 |

[Inspect the metal layers](https://sbstndb.github.io/asic-agent-bench/docs/routes.html?v=3&task=tensorcore-2x2x2&a=astra63-low-pilot-v1&b=inkling-through-medium-v1)
or [read the specification](https://sbstndb.github.io/asic-agent-bench/docs/tasks/tensorcore-2x2x2.html).

These layouts were regenerated from the submitted RTL with OpenROAD on ASAP7.
Seven physical measurements matched the original grades. The two trials used
different agent environments, so the example illustrates design trade-offs
without isolating the effect of the model.

## What the benchmark measures

The [catalogue](https://sbstndb.github.io/asic-agent-bench/docs/#catalogue) spans
53 tasks across five difficulty levels. Agents repair existing designs, build
new components, write verification code and optimize working implementations.

| Engineering task | Example | Evidence |
| --- | --- | --- |
| RTL and interconnect | [Asynchronous FIFO](https://sbstndb.github.io/asic-agent-bench/docs/tasks/fifo-async.html) | Data transfer across independent clocks |
| SystemC and RTL co-design | [DMA and banked scratchpad](https://sbstndb.github.io/asic-agent-bench/docs/tasks/tlm-dma.html) | Agreement between the transaction model and RTL |
| Network design | [8×8 SRAM crossbar](https://sbstndb.github.io/asic-agent-bench/docs/tasks/crossbar-8x8.html), [4×4 SRAM crossbar](https://sbstndb.github.io/asic-agent-bench/docs/tasks/crossbar-4x4.html) and [XY mesh](https://sbstndb.github.io/asic-agent-bench/docs/tasks/mesh-4x4.html) | Traffic scoreboards, tail latency, fairness and routed area |
| Processor design | [RV32 subset](https://sbstndb.github.io/asic-agent-bench/docs/tasks/rv32-mini.html) | Retirement traces checked against Sail |
| Formal verification | [Booth multiplier](https://sbstndb.github.io/asic-agent-bench/docs/tasks/lean-booth.html) | Machine-checked Lean 4 proof |
| Timing analysis | [Generated clock](https://sbstndb.github.io/asic-agent-bench/docs/tasks/sdc-generated-clock.html) | Timing analysis on SKY130 |
| Physical optimization | [RV32 area reduction](https://sbstndb.github.io/asic-agent-bench/docs/tasks/rv32-mini-ppa.html) | Routed area under per-program cycle limits |

### How to read the results

- **Correctness.** An independent grader evaluates the final workspace. A passing checkpoint can precede a failing final submission.
- **Efficiency.** Compare time, tool calls, tokens and cost. The dashboard distinguishes reported charges from estimated API costs.
- **Coverage.** Use *Common tasks only* to compare the same exercises. *Matched conditions only* also requires a shared comparison ID for each task.
- **Physical quality.** Compare area alongside timing, routing checks and task-specific performance requirements. A passing optimization task can still have negative slack.

[Measurement protocol](https://sbstndb.github.io/asic-agent-bench/docs/methodologie.html) · [Published run data (JSON)](docs/results.json) · [Project specification](specs.md)

[GT2N vs ASAP7 experiment](examples/gt2n/) · Compare identical GCD RTL at 1 GHz with same-scale GDS views.

## Quick start

Run the RTL smoke suite on x86-64 Linux with Docker, Make and Python 3.
No model credentials, Harbor installation or VM are required for this check.

```sh
git clone https://github.com/sbstndb/asic-agent-bench.git
cd asic-agent-bench
make image
make smoke
```

For each eligible RTL task, the suite checks that the starter fails, applies
the reference solution and checks that it passes. Starter failures appear in
the log. A successful suite exits with status zero.

### Run an agent

Harbor orchestrates Codex, Claude Code, Pi and OpenCode. Each VM trial starts
from a clean x86-64 disk overlay. The controller supplies the task brief and
starter files, keeps the official grader outside the guest and collects the
workspace, checkpoints and traces for review.

1. [Prepare the shared VM image](RUNNING.md#running-in-a-vm) and [check the installation offline](RUNNING.md#offline-qualification).
2. [Run a reference campaign](RUNNING.md#campaigns) using the [oracle configuration](configs/oracle.toml) before spending API credits.
3. [Configure a model matrix](configs/model-matrix.example.toml), [run in batches](RUNNING.md#running-in-batches) and [audit the submissions](RUNNING.md#local-audit-of-attempts).

Keep credentials and raw transcripts private. The [campaign exporter](scripts/export-campaign.py) prepares selected metrics for publication.

## Attribution and citation

The checkpoint and trajectory methodology draws on **[IC-Atlas: Benchmarking AI Agents for Chip Design from Specifications to Physical Layout](https://arxiv.org/abs/2612.04375)** by Qingyao Yang, Tianrun Gou, Wendong Xu, Chenchen Ding, Liang Chen, Kuan Li and Ngai Wong.
ASIC Agent Bench maintains its own task suite. The smoke cases are original.

Please cite [ASIC Agent Bench](CITATION.cff) and IC-Atlas when using the trajectory protocol.
Individual task briefs document their sources and adaptations.

- **Infrastructure** · [Harbor](https://github.com/harbor-framework/harbor) · [OpenROAD Flow Scripts](https://github.com/The-OpenROAD-Project/OpenROAD-flow-scripts) · [SystemC](https://github.com/accellera-official/systemc)
- **Benchmarks and design references** · [PostEDA-Bench](https://github.com/pengjas/posteda-bench) · [PULP common_cells](https://github.com/pulp-platform/common_cells) · [PULP AXI](https://github.com/pulp-platform/axi) · [OpenTitan](https://github.com/lowRISC/opentitan)

[Roadmap and proposed experiments](roadmap.md)
