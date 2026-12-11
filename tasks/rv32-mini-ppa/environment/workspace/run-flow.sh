#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
make -C "${ORFS_FLOW:?}" DESIGN_CONFIG="$PWD/config.mk" \
    BENCH_RTL="$PWD/core.sv" BENCH_SDC="$PWD/constraint.sdc" \
    WORK_HOME="$PWD/build" NUM_CORES="${BENCH_EDA_THREADS:-2}" finish metadata-generate
