#!/bin/bash
set -eu
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
make -C "${ORFS_FLOW:?}" DESIGN_CONFIG=/tests/config.mk BENCH_RTL=/workspace/design.v \
  BENCH_SDC=/tests/constraint.sdc WORK_HOME="$work/flow" NUM_CORES=2 finish metadata-generate
test -s "$work/flow/results/asap7/fabric/base/6_final.odb"
cp "$work/flow/reports/asap7/fabric/base/metadata.json" /logs/verifier/physical.json
python3 /tests/qualify.py /logs/verifier/physical.json
