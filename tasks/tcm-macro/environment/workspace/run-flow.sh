#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
python3 placement.py placement.json build/macros.tcl
make -C "${ORFS_FLOW:?}" DESIGN_CONFIG="$PWD/config.mk" BENCH_RTL="$PWD/tcm_macro.sv" \
    BENCH_SDC="$PWD/constraint.sdc" BENCH_MACROS="$PWD/build/macros.tcl" \
    WORK_HOME="$PWD/build" NUM_CORES="${BENCH_EDA_THREADS:-2}" finish metadata-generate
