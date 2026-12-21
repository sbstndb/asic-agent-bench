# Experimental project benchmarks

[Public challenges and figures](https://sbstndb.github.io/asic-agent-bench/docs/experiments.html)

These development probes run against pinned upstream sources. They are separate
from the qualified task catalogue. No leaderboard row can be derived from a
development probe. The probes do not invoke a model or require an API key.

## Reproduce

On Linux x86-64 with Git, Docker and Python 3.10+, use a clean source directory
and a new output directory. Skip the first two commands if the images exist.

```sh
make image
make systemc-image
python3 expert/prepare.py /data/expert-sources
python3 expert/measure.py /data/expert-sources /data/probe-01
diff -u expert/development.json /data/probe-01/development.json
python3 expert/test_score.py
```

Preparation fetches the revisions in [sources.json](sources.json) with no
recursive submodules. The clean-tree check accepts only the pinned revisions.
The local image ID may differ on a rebuild. Compare the probe records separately
in that case. The runner compiles serially in ephemeral network-disabled
containers, with read-only inputs, one build job, two CPU cores and a 5 GiB
memory ceiling. Logs stay in the output directory. To test a local development
copy use `expert/probe /data/expert-copy cpu` or replace `cpu` with `ibex`,
`axi` or `gemmini`. The latter runs host code from gemmini-rocc-tests.

For the optional Ibex comparison, build the physical image once and use a
fresh directory. Each ORFS job is limited to two cores and 7 GiB. Keep
the logs and databases for both designs.

```sh
make physical-image
python3 expert/measure.py --physical /data/expert-sources /data/probe-02
diff -u expert/physical/floorplan.json /data/probe-02/floorplan.json
```

Generate the isolated Gemmini tracker with JDK 21, curl and Maven Central
access. This executes Scala on the host. Use only trusted upstream sources
and a fresh work directory, never agent submissions. The simulation includes
a negative control that must fail on premature completion.

```sh
expert/chisel/generate /data/expert-sources /data/tracker
python3 expert/chisel/check.py /data/tracker > /data/tracker/results.json
diff -u expert/chisel/results.json /data/tracker/results.json
```

Run `python3 expert/publish.py` to rebuild the web dataset from the three
reviewed JSON files in this directory.

## Ibex public pilot v2

The [brief](agent/instruction.md) specifies legal edits, bus semantics and the
measurement window. Keep v1 calibration separate. The four archived candidates
did not receive v2 feedback. No official scores can be inferred from them.

Build the physical and SystemC images locally first. Use Clang/LLD 20.1.8 on
the controller and an empty output directory outside the repository. The
packager checks every upstream binary hash. Only send the generated instruction
and environment to a disposable guest. Never mount host checkouts or credentials.
The guest needs both local images at build time. Do not substitute a different
harness image for the base when building the trusted replay image.

```sh
make physical-image
python3 expert/agent/package.py /data/expert-sources /data/public-ibex
docker build --network=none -t ibex-public:v2 /data/public-ibex/environment
python3 expert/agent/test_measure.py
python3 expert/agent/test_v2.py
```

| Command in guest | Scope |
| --- | --- |
| `./measure check` | RTL file set, selected module headers and predictor wiring |
| `./measure` | Nine small CPU cases |
| `./measure fetch` | Three prefetch profiles |
| `./measure stall` | Three profiles with 20 cycles of consumer backpressure |
| `./measure programs` | 162 upstream cases plus 12 generated differential cases |
| `./measure physical synth` | Yosys mapping with ASAP7, cached in /tmp per RTL digest |
| `./measure physical floorplan` | ORFS floorplan with a 1 ns target. Later stages are optional |

Each generated program uses 64 loop iterations, conditional branches and
integer multiply, divide or remainder. An independent Python model supplies
the expected accumulator after every operation. The simulator checks every
store and the exact trace length. Variable instruction delays and grant
stalls are deterministic per case. This is a partial differential check.
It does not compare the full architectural state at every instruction.

### Controller-only holdout

Freeze once before evaluating any submission. Keep the directory private and
record its digest, image ID, public input and controller revision with the
campaign. Use the same frozen cases for all entries. Start by replaying the
original source tree as the workspace, then use a clean, immutable snapshot
of each final submission. A new freeze creates a separate experiment.

```sh
python3 expert/agent/freeze.py /data/private-v2 > /data/private-v2.sha256
image=$(docker image inspect -f '{{.Id}}' ibex-public:v2)
python3 expert/agent/replay.py "$image" /data/expert-sources \
  --holdout /data/private-v2 --digest "$(cat /data/private-v2.sha256)"
python3 expert/agent/replay.py "$image" /data/run/final \
  --holdout /data/private-v2 --digest "$(cat /data/private-v2.sha256)"
```

The controller stages only regular submitted RTL files in a read-only mount.
Without holdout arguments the replay is public-only. The private extension
adds four distinct stall trials across three profiles and 16 generated
programs at three delays. The pilot freeze commitment is
`69c1ca7e1025c3e17c553f1f8f6160f05743b5a0feb36ba75b9e43de85a2056e`.
Keep private logs out of the guest and public results. Isolate controller
replays from untrusted submissions and inspect RTL changes for manipulation
of simulation or parameter semantics. Static checks do not prove equivalence.
Physical stages are separate from replay. Timing and area remain diagnostic
until the routed baseline, resource budget and full workload suite qualify.

## Ibex upstream program regression

The controller can replay [riscv-tests](https://github.com/riscv-software-src/riscv-tests/tree/f163ddfc9b0bf78fb8180012ffcfc93427f780f0)
from the [pinned Ibex vendor directory](https://github.com/lowRISC/ibex/tree/b7dbf47a631d6b6485e3a06a8183d33dfc26c5d7/vendor/riscv-tests).
Credit goes to the Regents of the University of California and the RISC-V
contributors. Build inputs retain their upstream license. Only our bare-metal
adapter and measurements live here. These public programs do not belong in
a secret holdout. The v2 guest receives the public examples and their checks.

Use Clang and LLD with the RISC-V target (tested with Ubuntu 20.1.8 of both
tools), the SystemC image and a fresh output directory. Build once and share
the exact same images between designs. For a submission, stage only reviewed
regular RTL files in a readable directory. Keep vendor files pinned.

```sh
python3 expert/programs/build.py /data/expert-sources /data/programs
diff -u expert/programs/sha256.json /data/programs/sha256.json
expert/programs/run /data/expert-sources /data/programs > base.log
expert/programs/run /data/expert-sources /data/programs /data/candidate/rtl > candidate.log
python3 expert/programs/compare.py /data/programs base.log candidate.log
python3 expert/programs/test_compare.py
```

A failing simulation makes the runner exit nonzero after the suite. Retain the
log for diagnosis. The comparison rejects missing cases and requires a clean
baseline. Compiler changes may alter the image hashes. Rebuild the baseline
and all candidates together before comparing any new compiler configuration.

- Check all 39 RV32UI, eight RV32UM and one RV32UC assembly programs with
  adapted startup and pass/fail reporting. These include self-modifying
  code with FENCE.I and compressed instruction fetch across a page boundary.
- Run the upstream median filter, software multiply, quicksort, radix sort,
  Towers of Hanoi and vector addition on their original inputs. Retain the
  program result checks. Measure cycles and granted instruction reads between
  the two setStats writes, excluding initialization and result checking.
  Only completed self-checks count. The diagnostic speedup is the geometric
  mean of the 18 baseline-to-candidate kernel cycle ratios. A failure anywhere
  suppresses it. Apply the 10% instruction traffic cap separately to each kernel
  and delay. Short ISA tests do not contribute performance ratios.
- The model uses 128 KiB unified zero-initialized RAM, byte writes, one-cycle
  data responses, fixed 1/3/5-cycle instruction responses and a denied fetch
  grant every eleventh cycle. Every simulation starts with a fresh process.
  The cycle limit is five million per case. A 25-second wall timeout protects
  the runner. Inspect timeouts separately from functional mismatches.
- These are directed regression tests with a custom runtime. They do not
  provide architectural certification, instruction-by-instruction comparison,
  interrupt coverage, p99 latency or physical timing evidence. The upstream
  [Spike adapter](https://github.com/lowRISC/ibex/tree/b7dbf47a631d6b6485e3a06a8183d33dfc26c5d7/dv/cosim)
  and Sail formal flow are separate verification paths.

[Pilot measurements](programs/luna-pilot.csv) cover the upstream design
and four archived GPT-6 Luna xhigh submissions, in trial order. Each row
reports kernel-only counts for C and whole-program counts for assembly.
FAIL means the program did not complete successfully, including simulation
timeouts. This retrospective replay does not change the leaderboard.
The second trial passes functional checks but exceeds the traffic cap on
15 of 18 kernels and delays. The third forces the predictor on internally,
so its configuration compatibility is disputed.

## PULP AXI contention pilot v1

The [agent brief](interconnect/instruction.md) targets the existing
[PULP AXI crossbar](https://github.com/pulp-platform/axi/blob/5210dd43453c63c596d5bad32c4e751dec1396e3/src/axi_xbar.sv)
by Wolfgang Roenninger, Andreas Kurth, Florian Zaruba and contributors.
The controller keeps [common_cells](https://github.com/pulp-platform/common_cells)
and [tech_cells_generic](https://github.com/pulp-platform/tech_cells_generic)
at the revisions recorded in sources.json. Build the SystemC image first.

```sh
python3 expert/interconnect/package.py /data/expert-sources /data/public-axi
docker build --network=none -t pulp-axi:pilot /data/public-axi/environment
python3 expert/interconnect/test_pilot.py
python3 expert/interconnect/controller.py /data/private-axi --freeze pulp-axi:pilot > /data/axi.digest
python3 expert/interconnect/controller.py /data/private-axi --replay /data/expert-sources --digest "$(cat /data/axi.digest)"
python3 expert/interconnect/controller.py /data/private-axi --replay /data/run/final --digest "$(cat /data/axi.digest)"
```

Generate each private plan once. Preserve the digest and trusted image through
the campaign. Replay the pinned tree as a control before the first submission.
Only the public package goes to the guest. The agent runs `./measure` inside
the offline environment. The controller checks a fresh copy of the submitted
axi/src with fixed dependencies and retains its own logs. Review source
changes separately for configuration overrides, protocol shortcuts and
attempts to manipulate simulation output.

The pilot covers 24 read scenarios and two mixed scenarios per set, with
one public and two private sets. Private sets vary the read address schedule,
local ID and stall patterns. Mixed cases vary stall phase. Read sources
schedule offers by transaction number at six nominal injection rates.
They hold valid until acceptance and have a window of eight reads each.
Response latency includes offer stalls. A 24-cycle quiet check after the
last read is excluded from throughput. Fairness uses the first 512 target
acceptances in the saturated single-bank case. Mixed tests check four-beat
write payloads and ordering with synthetic targets. They do not model
read-after-write memory coherence.

The pilot reports a separate factor for the contention scenarios and for
the full set. Reproducing the baseline yields 1.0, with no improvement.
Functional errors and performance regressions fail replay. A successful
replay still requires inspection of the factors and RTL. The suite does
not certify every AXI variant, timing, area or full saturation beyond one
offer per port per cycle. It remains separate from the proposed eight-family
qualification score. Existing single-outstanding development results are
kept separately for comparison.

## Scope of the evidence

- Ibex uses the default RV32 core and separately tests aligned prefetch traffic.
  The controls use a temporary source copy. Raising the prefetch request limit
  from two to three is a sensitivity experiment. Integration limits, ISA
  regression and physical viability remain open. No clock rate is inferred
  from the simulation time step. The three programs sum consecutive integers,
  execute a straight addition chain or skip odd terms. Compare the same
  program and memory delay. ASAP7 setup and hold estimates at a 1 ns target
  use pre-placement floorplan data. Neither design meets setup there.
  Routed timing, power and physical verification remain open.
- PULP AXI uses the actual AXI crossbar with ATOPs disabled. The development
  fixture models read responses with a synthetic target, no SRAM macros.
  Mixed profiles combine four readers and four writers with four-beat INCR
  writes. Hotspots move by transaction count, independent of DUT speed.
  The fixture checks write payload and routing without read-after-write coherence.
  Verilator 5.020 reports upstream width and UNOPTFLAT warnings. Simulation
  completion does not certify timing or the absence of combinational loops.
- Gemmini uses the upstream software revision recorded by its gitlink. The
  adapter replaces RISC-V command emission and the fence with host instrumentation.
  It checks CPU arithmetic and descriptor bounds. No accelerator cycles are
  reported for that probe. A separate Chisel build emits the upstream
  DMACommandTracker alone. Its cycles cover byte returns and completions
  across four slots, with no compute array or memory system. The Chipyard revision comes from Gemmini's CHIPYARD.hash. Its
  default Gemmini gitlink differs from our selected generator. Full integration
  with [MxGen](https://github.com/ucb-bar/MxGen) and Chipyard remains pending.

## Gemmini block pilots

The task-specific brief and shared submission rules are the source for both
the VM instructions and the expandable contracts on the experiments page.
Regenerate the page data with `python3 expert/publish.py` after editing either.
Freeze a new pilot directory for each change. Keep earlier runs with their
original instruction, image, digest and verifier. Use revision 03fe0bf for V2
and 9f33f0d for V1. V3 changes the scheduler interface and scoring population.
Earlier scheduler submissions cannot be scored against the new workload.

Start with the verified checkout and tracker cache above. Run these commands
from the repository root. Choose fresh output paths. The physical steps use
the local physical image and run one block at a time.

```sh
src=/data/expert-sources
out=/data/gemmini-study
mkdir -p "$out"
expert/gemmini/generate "$src" /data/tracker "$out/gblocks"
python3 expert/gemmini/test_scoring.py
# Once per campaign. Reuse the same frozen directories for ALL candidates.
python3 expert/gemmini/pilot.py "$out/shared.json" --init-plan
for kind in dma bank batch; do
  dir="$out/$kind"
  python3 expert/gemmini/pilot.py "$dir" --build "$kind" --plan "$out/shared.json" --sources "$src" --rtl "$out/gblocks"
  python3 expert/gemmini/pilot.py "$dir" --replay "$dir/public/environment" --digest "$(cat "$dir/digest")" --evidence "$dir/self-check.json"
done
for block in mesh4 dma; do
  for stage in synth floorplan route finish; do
    expert/gemmini/physical "$out/gblocks" "$block" "$out/gppa-$block" "$stage"
  done
done
# Optional layout figure with host Pillow and DejaVu Sans
expert/gemmini/layout "$out/gppa-mesh4" mesh4 "$out/mesh4.png"
python3 expert/gemmini/collect.py "$out" "$out" > "$out/public-results.json"
```

The extraction keeps Gemmini's signed integer path and excludes unused MX
branches and Chipyard integration. The hash list in `gemmini/rtl.json`
pins the four generated files. Chisel reports two W002 dynamic index
warnings in Arithmetic.scala during each mesh elaboration. The tests cover
the selected unshifted integer configuration only. Upstream BSD terms travel with the workspace.
The four-bank adapter and the stream scheduler are benchmark code.
`expert/gemmini/run "$out/gblocks" mesh16` checks the bare mesh with direct
skewed inputs. Its single-job timings have different boundaries from the
two-client scheduler measurements.

Give the agent only `public/` with the supplied environment in a fresh VM.
Keep the controller's original digest, image and seed plan outside the guest.
Replay the exported workspace against that original digest. Record the printed
plan SHA-256 before opening submissions. A different plan defines a different
campaign. Use a fresh `--evidence` path outside the submission for each
replay to retain paired raw measurements and the RTL hash, including on
performance regressions. Keep these records private. Store the seed plan securely
for later model comparisons. The
initializer refuses to replace an existing plan. Twenty distinct private seeds
cover every phase of the nine-cycle bank stall pattern at least twice.
Profiles include deterministic controls. Repetition there checks consistency
and does not create independent observations.

The 29 public profiles and 580 private profiles must finish correctly.
The public run enforces regression limits but carries no weight in the
improvement factors. Private profile throughput uses the ratio of total
reference cycles to total candidate cycles on matched inputs. Each profile
gets one vote in its geometric mean. Both target and overall means must
exceed one. Retain the per-seed throughput floors and the large-batch
and scratchpad protections. The unmodified submission prints
`No consistent improvement` with exit code zero. A regression exits nonzero.

For each DMA or bank profile, sum sparse transaction histograms across all
private seeds and take rank ceil(0.99 × count). This yields 5,120 DMA
observations per profile and at least 40,960 bank observations. A one-cycle
increase at 6 cycles can be acceptable even though the relative change is
16.7%. Require mean latency within 10% and enforce an additional per-seed
tail limit. The public diagnostic reports its own distribution. See the
shared rules in `gemmini/common.md` for the exact limits. These engineering
tolerances do not estimate statistical confidence.

Review the diff, report and hardware
resource constraints separately. The simulation runner is for development
with reviewed RTL. It cannot certify synthesizability or resist arbitrary
hostile simulator code. Never publish private plans or mount agent projects
into the controller.

The physical runs cover BeatMerger and the bare 4×4 mesh. The 16×16 mesh,
scheduler and four banks have simulation evidence only. A single whole-word
write enable cannot implement the required byte masks directly. The ASAP7
flow uses a 1 ns clock and 200 ps I/O delays. These estimates do not establish
full-accelerator timing. Review `public-results.json` before updating
`gemmini/results.json` and running `python3 expert/publish.py`.

## Controller report contract

`python3 expert/score.py reference.json candidate.json` compares reports
created by the trusted controller. It does not collect or authenticate them.
[Tests](test_score.py) contain executable synthetic fixtures for all three
projects. Synthetic values must never enter a published comparison.

Both reports identify the project, pinned upstream revision, split, fixture
digest, fixed clock period in ps, SRAM bytes, external port width and MAC count.
The fixture binds the immutable workloads, input arrival schedules, resource
limits, flow configuration, tools and memory model. Each report supplies
post-route standard-cell area in square micrometres and explicit boolean gates.
The independent verifier must establish correctness, compatibility, upstream
regressions, bounded progress, setup and hold, routing and submission integrity.

[score.py](score.py) lists the required family weights and profiles. Each
family/profile pair is a fixed workload with the same useful work count on both
sides. Use cycles through completion including stalls and drain. Traffic counts
accepted instruction bus requests for Ibex and external bytes for the other
projects. Measure nearest-rank p99 in cycles from first offer to completion
over fetch requests, AXI transactions or GEMM invocations respectively.
For AXI, fairness is minimum divided by maximum normalized service among
continuously backlogged initiators of the same class. Do not mix idle ports
into this measurement. Preserve exact conflict-free throughput. Each profile
gets equal weight within its family. Use the same candidate for all profiles.
Freeze a candidate after private validation and before a single holdout.
A missing gate or profile invalidates the report. A regression has no ranking
score. The current thresholds are provisional. Energy is excluded pending
repeatable activity measurements.

## Provenance

Upstream licenses and contributor lists remain in the pinned trees.
[Ibex](https://github.com/lowRISC/ibex) is by lowRISC and contributors
(Apache 2.0). [AXI](https://github.com/pulp-platform/axi) is by the PULP
Platform contributors at ETH Zurich and the University of Bologna
(Solderpad 0.51). Its [Bender manifest](https://github.com/pulp-platform/axi/blob/5210dd43453c63c596d5bad32c4e751dec1396e3/Bender.yml)
pins common_cells and tech_cells_generic. [Gemmini](https://github.com/ucb-bar/gemmini)
is by UC Berkeley and contributors (BSD 3-Clause), with
[software](https://github.com/ucb-bar/gemmini-rocc-tests) and
[Chipyard](https://github.com/ucb-bar/chipyard) from the same ecosystem.
See the [benchmark attribution and IC-Atlas citation](../specs.md#attribution-and-provenance).
No upstream implementation or historical fix is distributed here.
