#!/usr/bin/env bash
set -euo pipefail
mkdir -p /logs/verifier
echo 0 > /logs/verifier/reward.txt
bash /tests/check-functional.sh
python3 /tests/qualify.py --functional /logs/verifier/functional.json

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
make -C "${ORFS_FLOW:?}" DESIGN_CONFIG=/tests/config.mk     BENCH_RTL=/workspace/core.sv BENCH_SDC=/tests/constraint.sdc     WORK_HOME="$work/flow" NUM_CORES=2 finish metadata-generate
test -s "$work/flow/results/asap7/rv32_mini/base/6_final.odb"
cp "$work/flow/reports/asap7/rv32_mini/base/metadata.json" /logs/verifier/physical.json
python3 /tests/qualify.py --physical /logs/verifier/physical.json
echo 1 > /logs/verifier/reward.txt
