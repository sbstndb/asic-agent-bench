#!/usr/bin/env bash
set -eu
mkdir -p /logs/verifier
echo 0 > /logs/verifier/reward.txt
cd /workspace
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
test -x run-flow.sh
python3 /tests/vectors.py "$work/vectors.hex"
iverilog -g2012 -s tb -o "$work/sim" mixed_tensor.sv /tests/tb.sv
vvp "$work/sim" "+vectors=$work/vectors.hex" "+metrics=/logs/verifier/functional.json"
vvp "$work/sim" "+vectors=$work/vectors.hex" "+metrics=$work/stream.json" "+events=$work/events"
python3 /tests/pipeline.py "$work" /logs/verifier/functional.json
if [[ ${BENCH_RTL_ONLY:-0} == 1 ]]; then
    exit 0
fi
make -C "${ORFS_FLOW:?}" DESIGN_CONFIG=/tests/config.mk \
    BENCH_RTL=/workspace/mixed_tensor.sv BENCH_SDC=/tests/constraint.sdc \
    WORK_HOME="$work/flow" NUM_CORES=2 finish metadata-generate
test -s "$work/flow/results/asap7/mixed_tensor_bench/base/6_final.odb"
python3 - "$work/flow/reports/asap7/mixed_tensor_bench/base/metadata.json" <<'PY'
import json
from pathlib import Path
import sys

metrics = json.loads(Path(sys.argv[1]).read_text())
metrics.update(json.loads(Path("/logs/verifier/functional.json").read_text()))
area = metrics.get("finish__design__instance__area")
if area and area > 0:
    metrics["tiles_per_cycle_per_um2"] = metrics["tiles_per_cycle"] / area
Path("/logs/verifier/physical.json").write_text(json.dumps(metrics, indent=2) + "\n")
PY
python3 /tests/qualify.py /logs/verifier/physical.json
echo 1 > /logs/verifier/reward.txt
