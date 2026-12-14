#!/bin/bash
set -euo pipefail
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
make -C "${ORFS_FLOW:?}" DESIGN_CONFIG=/tests/config.mk BENCH_RTL=/workspace/design.v \
  BENCH_WRAPPER=/tests/system.v BENCH_MACROS=/tests/place.tcl BENCH_SDC=/tests/constraint.sdc \
  WORK_HOME="$work/flow" NUM_CORES=2 finish metadata-generate
export BENCH_FINAL_ODB="$work/flow/results/asap7/sram_system/base/6_final.odb"
export BENCH_MACRO_REPORT=/logs/verifier/macros.tsv
"$ORFS_FLOW/../tools/install/OpenROAD/bin/openroad" -exit /tests/macros.tcl
cp "$work/flow/reports/asap7/sram_system/base/metadata.json" /logs/verifier/physical.json
python3 /tests/qualify.py /logs/verifier/physical.json
