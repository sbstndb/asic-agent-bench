#!/bin/bash
set -eu
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
make -C "${ORFS_FLOW:?}" DESIGN_CONFIG="$PWD/config.mk" BENCH_RTL="$PWD/design.v" \
  BENCH_WRAPPER="$PWD/system.v" BENCH_MACROS="$PWD/place.tcl" \
  BENCH_SDC="$PWD/constraint.sdc" WORK_HOME="$work/flow" NUM_CORES=2 finish metadata-generate
cp "$work"/flow/reports/asap7/sram_system/base/metadata.json physical.json
