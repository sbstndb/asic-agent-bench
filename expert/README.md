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

## Scope of the evidence

- Ibex uses the default RV32 core and separately tests aligned prefetch traffic.
  The controls use a temporary source copy. Raising the prefetch request limit
  from two to three is a sensitivity experiment. Integration limits, ISA
  regression and physical viability remain open. No clock rate is inferred
  from the simulation time step.
- PULP AXI uses the actual AXI crossbar with ATOPs disabled. The development
  fixture models read responses with a synthetic target, no SRAM macros.
  Verilator 5.020 reports upstream width and UNOPTFLAT warnings. Simulation
  completion does not certify timing or the absence of combinational loops.
- Gemmini uses the upstream software revision recorded by its gitlink. The
  adapter replaces RISC-V command emission and the fence with host instrumentation.
  It checks CPU arithmetic and descriptor bounds. No accelerator cycles are
  reported. The Chipyard revision comes from Gemmini's CHIPYARD.hash. Its
  default Gemmini gitlink differs from our selected generator. Integrating the
  chosen generator, its transitive dependencies and the RTL simulator is pending.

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
