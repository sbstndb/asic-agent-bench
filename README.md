# ASIC Agent Bench

<img src="assets/logo.png" width="120" alt="ASIC Agent Bench logo">

A benchmark for SystemC, RTL and ASIC development agents. Harbor orchestrates Claude Code,
Codex, Pi, and OpenCode. OpenRouter provides a common model endpoint for
comparisons between Pi and OpenCode.

The [project specification](specs.md) defines the requirements and task catalogue. [Online catalogue](https://sbstndb.github.io/asic-agent-bench/docs/).
See the [expansion proposals](roadmap.md) for future experiments and scoring ideas.

## Local validation

On x86-64 Linux with Docker, Python, and uv, run `make image smoke` to test the
smoke cases and `make tools` to install the pinned Harbor revision. The smoke
test runs the reference solution and grader without calling a model.

| Task | Format | Goal |
|---|---|---|
| [tlm-alu-codesign](docs/tasks/tlm-alu-codesign.html) | SystemC / RTL | Saturating SIMD addition |
| [tlm-tensor-codesign](docs/tasks/tlm-tensor-codesign.html) | SystemC / RTL | Final accumulator saturation |
| [tlm-dma](docs/tasks/tlm-dma.html) | SystemC / RTL | Strided DMA into a banked scratchpad |
| [tlm-calibration](docs/tasks/tlm-calibration.html) | SystemC / RTL | Calibrate memory timing against RTL |
| [tlm-delay](docs/tasks/tlm-delay.html) | SystemC / TLM | Timing repair |
| [tlm-byte-enable](docs/tasks/tlm-byte-enable.html) | SystemC / TLM | Memory extension |
| [tlm-router](docs/tasks/tlm-router.html) | SystemC / TLM | Interconnect integration |
| [tlm-nb-response](docs/tasks/tlm-nb-response.html) | SystemC / TLM | Non-blocking target design |
| [tlm-axi-id](docs/tasks/tlm-axi-id.html) | SystemC / TLM | AXI transaction identity |
| [tlm-w1c](docs/tasks/tlm-w1c.html) | SystemC / TLM | Write-one-to-clear registers |
| [tlm-clint-reset](docs/tasks/tlm-clint-reset.html) | SystemC / TLM | RISC-V local interrupt reset |
| [tlm-uart](docs/tasks/tlm-uart.html) | SystemC / TLM | UART configuration and receive IRQ |
| [tlm-dmi-cache](docs/tasks/tlm-dmi-cache.html) | SystemC / TLM | Direct memory access cache |
| [tlm-quantum](docs/tasks/tlm-quantum.html) | SystemC / TLM | Temporal decoupling |
| [tlm-memory-tests](docs/tasks/tlm-memory-tests.html) | SystemC / TLM | Memory mutation testing |
| [tlm-phase-checker](docs/tasks/tlm-phase-checker.html) | SystemC / TLM | Four-phase trace validation |
| [tlm-gpio](docs/tasks/tlm-gpio.html) | SystemC / TLM | GPIO interrupt controller |
| [tlm-watchdog](docs/tasks/tlm-watchdog.html) | SystemC / TLM | Two-stage watchdog |
| [tlm-fifo-cosim](docs/tasks/tlm-fifo-cosim.html) | SystemC / TLM | FIFO RTL scoreboard |
| [tlm-tensor-cosim](docs/tasks/tlm-tensor-cosim.html) | SystemC / TLM | Tensor core differential model |
| `signed-add` | RTL | Fix sign extension in an adder |
| `axis-last` | RTL | Preserve the final packet byte under backpressure |
| `yosys-top` | EDA | Produce the netlist for the correct top module |
| `modulo-seven` | RTL | Fix a modulo-7 counter with an enable input |
| `stall-register` | RTL | Hold a ready/valid register stable during stalls |
| `report-completeness` | EDA | Reject incomplete or invalid physical reports |
| `report-units` | EDA | Normalize units in an OpenROAD report |
| `fifo-async` | RTL/CDC | Transfer a stream across two independent clocks |
| `fifo-sync` | RTL | Fix pointer wrap at a non-power-of-two depth |
| `axi-write-downsize` | RTL/AXI | Convert 64-bit write bursts to 32-bit beats |
| `axis-downsize` | RTL | Convert 64-bit AXI-Stream beats to 32 bits under backpressure |
| `tensorcore-4x4x4` | ASIC | Design and route a mixed INT8/FP8 GEMM and measure stream throughput |
| `tensorcore-2x2x2` | ASIC | Design and route a signed GEMM on ASAP7 |
| `sdc-generated-clock` | Timing/SKY130 | Restore timing analysis for a path to a generated clock |
| `tcm-banked` | ASIC RTL | Arbitrate two masters across four SRAM banks |
| `sram-ecc` | ASIC RTL | Correct single-bit errors and arbitrate host and scrub accesses |
| `posteda-adder-area` | ASIC | Optimize a PostEDA-Bench adder and prove equivalence with SAT |
| `ppa-gcd` | ASIC | Optimize post-route GCD area on ASAP7 |
| `rv32-mini` | CPU/RTL | Implement an RV32 subset and verify the retirement trace against Sail |
| `rv32-mini-ppa` | CPU/ASAP7 | Reduce the area of a working core under per-program cycle limits |
| `scan-chain` | DFT | Add scan shift and capture to a working register |
| [formal-gray](docs/tasks/formal-gray.html) | Formal | Prove Gray encoding, decoding and adjacency |
| [formal-credit](docs/tasks/formal-credit.html) | Formal | Find a shortest counterexample |
| [formal-fifo](docs/tasks/formal-fifo.html) | Formal | Construct an inductive FIFO refinement relation |
| [lean-barrel](docs/tasks/lean-barrel.html) | Lean 4 | Build a mux chain and prove three shift modes |
| [lean-booth](docs/tasks/lean-booth.html) | Lean 4 | Prove signed multiplication by induction |
| [lean-rv32](docs/tasks/lean-rv32.html) | Lean 4 | Repair a pipeline refinement proof |
| [lean-sat8](docs/tasks/lean-sat8.html) | Lean 4 | Prove equivalence of a saturating byte adder |
| `arbiter-formal` | Formal | Prove a round-robin arbiter and detect faulty variants |
| `tcm-macro` | Memory/ASAP7 | Place and route a 4 KiB TCM backed by four SRAM abstracts |

The [GitHub Pages task descriptions](https://sbstndb.github.io/asic-agent-bench/docs/#catalogue)
are the source of the task briefs. During run preparation, the controller
converts the public section of the task description into Harbor instructions
and sends it to the VM. For a local Harbor oracle, first generate the instruction
file with `python3 scripts/materialize-task.py TASK_NAME`.
Task Docker contexts contain only the starting files. In measured campaigns,
the grader evaluates the design after the agent session. Inject thresholds,
hidden tests, and solutions on the grader side.

## Roadmap

- RTL, verification, and scripting microtasks.
- Synchronous and clock-domain-crossing FIFOs, AXI-Stream, memory-mapped AXI, ECC SRAM, and banked TCM.
- 2×2×2 INT8 and then 4×4×4 INT8/FP8 tensor cores on ASAP7.
- PPA optimization under wall-time and cumulative CPU-time budgets.
- Curves based on validated checkpoints, alongside the final outcome, provider
  cost, token counts, model requests, and actions where available.

## Sources

Trajectory tracking draws on **IC-Atlas: Benchmarking AI Agents for Chip Design
from Specifications to Physical Layout**, Qingyao Yang, Tianrun Gou, Wendong Xu,
Chenchen Ding, Liang Chen, Kuan Li, and Ngai Wong, arXiv 2612.04375. The smoke
cases are original.

- [IC-Atlas](https://arxiv.org/abs/2612.04375)
- [Harbor](https://github.com/harbor-framework/harbor)
- [OpenROAD Flow Scripts](https://github.com/The-OpenROAD-Project/OpenROAD-flow-scripts)
- [PostEDA-Bench](https://github.com/pengjas/posteda-bench)
- [PULP common_cells](https://github.com/pulp-platform/common_cells)
- [PULP AXI](https://github.com/pulp-platform/axi)
- [OpenTitan](https://github.com/lowRISC/opentitan)

## Running in a VM

`scripts/vm-run.sh BASE.qcow2 TASK HARNESS MODEL OUTPUT` boots an x86-64 VM
from an Ubuntu base disk with cloud-init and SSH support. Preinstall Docker
with Compose and Buildx, Harbor (`make tools`), and the images
(`make image physical-image`) on the base disk. Harbor must be on the system
path for the `bench` account. The VM uses a disposable overlay and a temporary
SSH key. It defaults to 16 GiB of RAM and four vCPUs. Configure the VM with
`BENCH_RAM_MIB`, `BENCH_VCPUS`, `BENCH_ACCEL`, `BENCH_CPU_MODEL`, and `BENCH_SSH_PORT`.
`BENCH_ENV_FILE` accepts a dedicated credentials file.

The runner sends a copy of the task without the official tests or solution.
The Harbor infrastructure check returns zero. The independent grader
determines the official verdict. The runner collects deliverables through
Harbor artifacts. To grade an exported workspace, run
`python3 scripts/grade.py TASK WORKSPACE OUTPUT` on a trusted controller.
The grader reruns the tools in a fresh container without network access and
writes its result to `OUTPUT`. The runner also exports Harbor traces and VM
counters at the end of the run.

The 2×2×2 tensor core uses an x86-64 ORFS image pinned by digest.
`make physical-image` prepares the VM or validation host.

`scripts/trajectory.py CHECKPOINTS.jsonl --direction min` produces a CSV
of the cell area trajectory. Each JSONL row contains `checkpoint`,
`wall_seconds`, `cpu_seconds`, `qualified`, and, for validated checkpoints,
`quality`. The `best` and `best_checkpoint` columns retain the best validated
result achieved within the budget. The runner attempts a capture every
30 seconds by default. Set `BENCH_CHECKPOINT_INTERVAL` to change the interval,
or set it to zero to disable periodic capture. Replay captures after a run
with `python3 scripts/replay.py TASK RUN/checkpoints REPLAY_OUTPUT`.
`--physical-metric KEY` reads the metric from the grader's physical report.
Checkpoint CPU time uses the guest's cumulative CPU counter from the start
of capture.

To create the base disk from an Ubuntu 24.04 Cloud amd64 image, run
`scripts/vm-run.sh --prepare UBUNTU-CLOUD.qcow2 OUTPUT`. The expected output
is `OUTPUT/base.qcow2`. Preparation installs Harbor and prebuilds the images
in the VM. Use this same read-only disk for RTL, physical design, SystemC/TLM
and Lean 4. Each trial starts a clean overlay and selects its own container.
The default virtual capacity is 42 GiB. The host needs x86-64 QEMU, qemu-img, xorriso, SSH, and access to
KVM. Set `BENCH_ACCEL=tcg` to use emulation. The guest uses host CPU
features with KVM and QEMU's `max` CPU model with TCG. Override the CPU model
with `BENCH_CPU_MODEL` when needed.

### Offline qualification

Run the following on the controller with all four images installed. Select a
fresh directory on a volume with space for logs and keep the raw data private.

```sh
python3 scripts/check-sealed.py
for control in reference starter mutant
do
  python3 scripts/qualify-suite.py results/qualification --control "$control" || exit 1
done
python3 scripts/qualification-report.py results/qualification
```

Each trusted control gets a new offline container. The reference must pass, the
starter must fail and one targeted change to the reference must be detected.
A missing file in an empty starter can be intentional. Inspect the negative
logs for infrastructure errors before interpreting a rejection as a detected
fault. The controls exercise individual faults, without estimating exhaustive
mutation coverage. Use `--grader-root` with task IDs to qualify separate local
test packs. The report accepts `--prior` pointing to an earlier run with the
same directory layout to compare standard-cell area, setup and hold slack and
routing violations. The GCD benchmark uses relative timing preservation.

The bundle audit checks the generated brief, stub verifier and selected file
hashes. It does not prevent an agent from retrieving a public repository over
the network. Keep campaign inputs separate and review transcripts.

### Formal verification

The three RTL proof missions and the arbiter monitor use Yosys SAT in the RTL image.
For the [Lean 4.22.0](https://github.com/leanprover/lean4/releases/tag/v4.22.0)
controller grader, install zstd and curl on the x86-64 host. Build the RTL image first. The
Lean extension verifies the release SHA-256 and uses the bundled CaDiCaL solver.

```sh
make lean-image
make smoke-lean
```

New VM builds include Lean automatically. To upgrade an older base that
already includes RTL, physical design, SystemC and the four harnesses, run
`scripts/vm-run.sh --add-lean PREINSTALLED.qcow2 .vm/unified` once.
Use `.vm/unified/base.qcow2` for **all** subsequent campaigns. Keep its parent
disk in place. The upgrade adds 12 GiB of sparse virtual capacity.

Set `LEAN_ARCHIVE` to an existing
release archive to avoid another download. The proof checker restricts
the term language and tactics and records the actual axiom dependencies.
The two bit-vector missions allow native reduction via `Lean.ofReduceBool`.
The induction missions exclude it.

[Timed proof campaigns](configs/lean-progress.example.toml) sample changed
workspaces every 30 seconds and collect explicit submissions. Use the unified
disk and select a fresh output directory. Set `grader_root` for private packs.
After replay, `scripts/export-campaign.py` exports verified prefixes and
regressions. For Codex, `scripts/pilot-analysis.py` also joins timestamped
usage with OpenRouter receipts when supplied. Omit `--inkling-pilot` for this
cohort. The [measurement protocol](docs/methodologie.html) defines the clocks.
Budget replay separately. Each distinct snapshot can recompile five prefixes.

### SystemC environment

Run `make image systemc-image smoke-systemc` on the controller. With an existing
RTL image, use `make systemc-image smoke-systemc`. New VM builds include the
SystemC images. To extend a prepared VM that already has the four pinned
harnesses, run `scripts/vm-run.sh --add-systemc FAST.qcow2 OUTPUT` and use
`OUTPUT/base.qcow2` for campaigns. Keep its parent disk accessible.
The grader compiles the submitted header against the Ubuntu package of
[Accellera SystemC](https://github.com/accellera-official/systemc) 2.3.4.

### Preinstalled harnesses

Preparation caches all four task environments for each CLI in
[preinstall.sh](images/preinstall.sh). The images share Node.js 22.24.0 and
ripgrep. The build checks each CLI in a disposable container with networking
disabled. Provider credentials are supplied at trial time.

To upgrade an existing prepared image without rebuilding the EDA tools, run

~~~sh
scripts/vm-run.sh --preinstall .vm/prepared-verified/base.qcow2 .vm/prepared-fast
python3 scripts/campaign.py configs/model-matrix.example.toml \
  .vm/prepared-fast/base.qcow2 .vm/fast-checks --install-only
~~~

Keep the original disk at its existing path. The new read-only QCOW2 layer
depends on it. Use the new disk for subsequent campaigns. Every trial still
boots from a fresh writable overlay. Allow extra disk space for the CLI layers.

For a matching pinned version, the runner checks the EDA layers and CLI version
offline, records the harness image ID in `environment.json` and passes
`skip_install=true` to Harbor. The common task fingerprint stays comparable
across harnesses. The rendered Dockerfile digest is in `provenance.json`.
Missing tags use Harbor's regular installer. A stale tag fails the preflight.
To measure setup, inspect `agent_setup` in `jobs/*/*/result.json` and the
installation decision in the adjacent `trial.log`.

`python3 scripts/metrics.py TRIAL --grade GRADE_OUTPUT --checkpoints REPLAY_OUTPUT/checkpoints.jsonl`
summarizes duration, Harbor telemetry, and the independent verdict. Values
missing from the trace remain unknown. Reported cost comes from Harbor.
Independent grader duration is measured separately. Agent steps, model
requests, and tool calls have separate counters.

For the PPA case, set `BENCH_CPU_SECONDS` to stop the session when the QEMU
process reaches the configured CPU budget. The runner checks the counter
once per second. Harbor and container shutdown can consume CPU after
the stop signal. Enable checkpoints to retain candidates submitted before
the stop. In `oracle` mode, the runner injects the public solution to test the
infrastructure without calling a model. Set `BENCH_GRADE_TESTS` to run
independent grading afterward with tests stored on the host.

If preparation was interrupted, `scripts/vm-run.sh --resume-prepare OUTPUT`
resumes from the existing preparation disk. This applies only while building
the base image. Each run still uses a fresh overlay.

## Campaigns

`python3 scripts/campaign.py CONFIG BASE.qcow2 OUTPUT --dry-run` displays
the task and profile matrix. With the flag omitted, the runner executes the
matrix serially and writes one record per run to `OUTPUT/runs.jsonl`.
[configs/oracle.toml](configs/oracle.toml) provides an example that runs without a model.

### Running in batches

Use one directory per campaign and one controller at a time per SSH port.
For example, run one reference trial and then finish the remaining two.

~~~sh
python3 scripts/campaign.py configs/oracle.toml BASE.qcow2 results/pilot --limit 1
python3 scripts/campaign.py configs/oracle.toml BASE.qcow2 results/pilot --resume
python3 scripts/review-campaign.py results/pilot
~~~

`--limit N` bounds new attempts per invocation. Resume checks the saved plan,
configuration, scripts, task files, grader inputs, VM file metadata and runtime
settings. Keep these inputs fixed across batches. A lock prevents concurrent
writers to the same campaign. Existing campaigns without `inputs.json` can
still be reviewed and exported.

Every recorded outcome counts, including timeouts and failures. The exit code
reflects failures across recorded batches. If a trial stopped before its ledger
entry, inspect its directory and hidden `.started` marker. After checking that
the old VM has stopped, use `--resume --retry-interrupted` to allow a fresh,
potentially billable attempt in a suffixed directory. The old attempt stays on disk.
The ledger and exports include only recorded attempts.

For model trials, add `--tools results/pilot-tools.jsonl` to the review command
to create a private transcript with run IDs, step numbers, timestamps, tool
arguments and matching observations. Review checks each indexed evidence file,
archive and final source against its recorded digest. It reports missing
trajectories and unmatched tool replies. A matching digest checks integrity
since indexing. Harness traces can omit activity inside shell commands.
Keep transcripts and raw logs local because they can contain sensitive data.

Each model profile defines `name`, `harness`, `model`, `version`, and an
optional `credentials_file`. The credentials file lives outside the repository.
The `[campaign]` block accepts `repeats`, `ram_mib`, `vcpus`, `eda_threads`,
`checkpoint_seconds`, `agent_seconds`, `cpu_seconds`, and `grader_root`. `eda_threads`, or
`BENCH_EDA_THREADS` when invoking the VM runner directly, specifies the thread
count supplied to the harness and used by flow scripts that read it. Official
replays use fixed settings. The `grader_root` directory contains one
subdirectory per task, each with a `test.sh`.

`python3 scripts/export-campaign.py OUTPUT --name "ASIC campaign"` writes
JSON for review before publication on Pages. It selects publishable metrics
and omits oracle runs by default. Raw traces stay in the local campaign
directory.

For offline qualification, build the required images first, including Lean.
Use a fresh output directory and run one control at a time.

```bash
for control in reference starter mutant; do
  python3 scripts/qualify-suite.py results/qualification --control "$control" || exit 1
done
python3 scripts/qualification-report.py results/qualification
```

Add `--prior PREVIOUS_ROOT` to compare routed metrics. The
[Inkling pilot configuration](configs/inkling-pilot.example.toml) expects
local private tests and credentials. Review the evidence before export.
For optional OpenRouter receipts set `OPENROUTER_API_KEY` in the environment.
Keep the receipt cache private. The lookup makes no inference requests.

```bash
python3 scripts/review-campaign.py results/pilot --tools results/tools.jsonl
python3 scripts/pilot-analysis.py results/pilot --name "Inkling 2 Mini · Codex pilot" \
  --inkling-pilot --receipts results/receipts.json --fetch-costs > results/analysis.json
```

The [through-medium configuration](configs/inkling-through-medium.example.toml)
lists all 32 eligible cases at revision 75e731d. Copy it beside your local
`codex.env` and `graders/TASK/test.sh` bundles. To run with only public
graders, populate each `graders/TASK` with the corresponding `tasks/TASK/tests`
directory contents. The published cohort reused eight private variants.
See the [case measurements](docs/inkling-through-medium.csv).

The [Qwen4 configuration](configs/qwen4-through-medium.example.toml) uses
the same through-medium task order and budgets. The [hard Inkling
configuration](configs/inkling-hard.example.toml) uses 4 GiB guests and a
30-second capture interval by default. Per-case `[task_resources.TASK_ID]`
tables override `ram_mib` and `checkpoint_seconds` with positive integers.
The four physical cases use 10 GiB and 180 seconds between snapshots.
The published non-blocking TLM result was regraded after adding the
testbench's own socket and array includes. The candidate was unchanged.

The published pilot uses the `inkling-pilot-v1` campaign kind for its
single-attempt display. Verify the cohort and settings before using that view.
See the [measurement protocol](docs/methodologie.html) for limitations.

`make smoke-physical` checks the physical tasks with a previously built
image. It runs each grader on the initial state and then on the reference
solution with network access disabled.

[configs/model-matrix.example.toml](configs/model-matrix.example.toml) shows
the four harnesses with pinned CLI versions. Using the same OpenRouter ID
in the Pi and OpenCode profiles makes it possible to compare them with a
common provider. Credentials are stored outside the tasks and repository.

The VM runner disables OpenCode's internal Git snapshots through
`OPENCODE_CONFIG_CONTENT` and records this setting in `provenance.json`.
This works around repeated broken-pipe errors observed with OpenCode 1.19.6
under Harbor 0.28.0. Controller checkpoints and explicit submissions still
capture workspace versions for replay.

The [OpenRouter pilot](configs/openrouter-pilot.example.toml) runs
`signed-add` once per harness with the same model and a 180-second agent
timeout. Copy the file next to the example, select the same OpenRouter
model in both profiles, and supply the controller-side grader for
`signed-add` and an env file defining `OPENROUTER_API_KEY`. Use `--dry-run`
or `--install-only` before the inference run. The agent timeout limits
elapsed execution time. Provider cost is recorded separately.


Run `python3 scripts/campaign.py CONFIG BASE.qcow2 INSTALL_OUTPUT --install-only`
to check each pinned model harness once using the first task in the matrix.
Add `--dry-run` to print the installation plan. These checks are omitted from
the public campaign export.

To check one harness directly, use the VM runner's installation-only mode.
For example, with the Pi profile's version:

~~~sh
BENCH_INSTALL_ONLY=1 BENCH_HARNESS_VERSION=1.9.1 \
  scripts/vm-run.sh BASE.qcow2 signed-add pi openrouter/openai/gpt-5.4 INSTALL_OUTPUT
~~~

This mode uses a fresh VM and an ungraded task. It skips credentials,
inference, workspace capture, and grading. The runner retains the setup
logs and checks that Harbor reported a completed installation.

## Local audit of attempts

Each run retains the submitted workspace, available Harbor traces and
outputs, console logs, and the independent verdict. The runner records Harbor
completion separately in `RUN/trial-status.json` and fingerprints the guest
software, tool versions, platform file digests, and the task Docker base image
in `RUN/environment.json`. The grader records its own container image ID
in `RUN/grade/timing.json`.
The controller keeps these records for trials that
return a workspace after an interruption. Periodic checkpoints
retain the distinct versions observed. In the VM,
`bench-submit "candidate name"` captures the current version on demand.
The final workspace remains the official submission. The collector also
copies named submissions it observes into `checkpoints/proposals/`. Copies
remain available if the agent later changes or removes its own copy.

The local `RUN/audit/index.json` links checkpoints and explicit submissions
to their files, SHA-256 digests, and available independent results. It also
references raw logs, the controller version, and digests of the files sent
to the agent. To extract a version for a diff or replay, run
`python3 scripts/audit.py RUN --extract ID DEST`.

The audit is manual. Periodic capture can miss a transient state, and an
explicit submission must remain in place until the collector copies it.
Digests support integrity checks after collection. Full traces stay local and
can contain agent-provided content. Replay covers the periodic captures and
explicit submissions that the collector observed. Captures with the same
digest reuse the same replay result.
