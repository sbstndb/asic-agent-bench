# Running ASIC Agent Bench

[Project overview](README.md) · [Task catalogue](https://sbstndb.github.io/asic-agent-bench/docs/#catalogue) · [Measurement protocol](https://sbstndb.github.io/asic-agent-bench/docs/methodologie.html)

Run commands from the repository root. Start with the [local RTL smoke test](README.md#quick-start) to check Docker and the grader without a VM or API credentials.

| Goal | Instructions |
| --- | --- |
| Prepare a reusable x86-64 base disk | [VM setup](#running-in-a-vm) |
| Check the toolchain without a model | [Offline qualification](#offline-qualification) |
| Set up specialized environments | [Formal verification](#formal-verification) · [SystemC](#systemc-environment) |
| Cache agent CLIs | [Preinstalled harnesses](#preinstalled-harnesses) |
| Plan, run and resume trials | [Campaigns](#campaigns) · [Batches](#running-in-batches) |
| Inspect submissions and traces | [Local audit](#local-audit-of-attempts) |

## Task inputs

The controller turns the public section of a [task brief](https://sbstndb.github.io/asic-agent-bench/docs/#catalogue)
into Harbor instructions. For a local Harbor oracle, generate the instruction file
with `python3 scripts/materialize-task.py TASK_NAME`. In measured campaigns,
keep the official tests, thresholds and reference solutions on the grader side.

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

### Interconnect campaign

The [fabric comparison](configs/fabrics.example.toml) defines four serial trials.
Keep the controller copies of both graders outside the agent VM. After building
the physical image, run the following from the repository root with a fresh
working directory.

```bash
work=$(mktemp -d)
cp configs/fabrics.example.toml "$work/campaign.toml"
mkdir "$work/graders"
for task in crossbar-4x4 mesh-4x4; do
  cp -R "tasks/$task/tests" "$work/graders/$task"
done
python3 scripts/campaign.py "$work/campaign.toml" BASE.qcow2 "$work/runs" --dry-run
```

For a measured campaign, place the profile credentials in the private
`$work/codex.env`, replace `BASE.qcow2` with the prepared disk path and
remove `--dry-run`. Choose persistent storage for the work directory before
starting paid runs. Each run can use four agent hours plus independent
routing and checkpoint replays. The example uses a ten-minute capture interval.

The grader writes per-window service data to `grade/network.json` and ORFS
metrics to `grade/physical.json`. The campaign export takes the worst latency,
lowest throughput and worst hotspot spread across repeated traffic windows.
For reference calibration, regenerate a service diagram with
`python3 scripts/fabric-figure.py TASK RUN/grade/network.json` using the
appropriate reference run. This updates the corresponding Pages asset.

The separate [8×8 example](configs/crossbar-8x8.example.toml) uses the same
procedure with only the `crossbar-8x8` grader directory and a fresh output
path. Plan for a full physical flow per distinct replayed submission.
The 8×8 example captures workspaces but disables automatic replay to limit
routing cost. The final submission still receives full grading.
For v1.1 rebuild the grader bundle and workspace together. Retain the
SS and FF reports and JSON files alongside physical.json. The v1.1 reference
uses 3,410.22 µm² of standard cells. Supply both repair.tcl and
route-margin.tcl with config.mk. These implementation hooks increase the
CTS buffer allowance and target extra slack during global routing.
The independent checks use the original v1.1 SDC on both corners.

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
