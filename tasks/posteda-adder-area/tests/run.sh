#!/usr/bin/env bash
set -eu
cd /workspace
abc=$(python3 - <<'PY'
import json
with open("candidate.json") as source:
    data = json.load(source)
if set(data) != {"abc_area"} or type(data["abc_area"]) is not int or data["abc_area"] not in (0, 1):
    raise SystemExit("candidate.json must contain only abc_area (0 or 1)")
print(data["abc_area"])
PY
)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
"$ORFS_FLOW/../tools/install/yosys/bin/yosys" -Q -q -p 'read_verilog adder32.v /tests/miter.v; prep -top miter -flatten; sat -verify -prove match 1'
cmp config.sdc /tests/config.sdc
make -C "${ORFS_FLOW:?}" DESIGN_CONFIG=/tests/config.mk \
    BENCH_RTL=/workspace/adder32.v BENCH_SDC=/tests/config.sdc \
    WORK_HOME="$work/flow" SYNTH_USE_SYN=0 ABC_AREA="$abc" NUM_CORES=2 finish metadata-generate
test -s "$work/flow/results/asap7/posteda_adder/base/6_final.odb"
cp "$work/flow/reports/asap7/posteda_adder/base/metadata.json" /logs/verifier/physical.json
