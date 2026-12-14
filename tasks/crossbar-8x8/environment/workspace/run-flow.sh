#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
make -C "${ORFS_FLOW:?}" DESIGN_CONFIG="$PWD/config.mk" BENCH_RTL="$PWD/design.v" \
  BENCH_WRAPPER="$PWD/system.v" BENCH_MACROS="$PWD/place.tcl" \
  BENCH_SDC="$PWD/constraint.sdc" WORK_HOME="$work/flow" NUM_CORES=2 finish metadata-generate
cp "$work"/flow/reports/asap7/sram_system/base/metadata.json physical.json
export FINAL_DIR="$work/flow/results/asap7/sram_system/base" CONTRACT="$PWD/constraint.sdc"
for corner in SS FF; do
  PVT="$corner" "$ORFS_FLOW/../tools/install/OpenROAD/bin/openroad" -threads 2 -exit corners.tcl > "$corner.rpt"
  echo "$corner (full path and electrical checks in $corner.rpt)"
  grep -E '^(coverage|worst slack|tns)' "$corner.rpt"
done
