#!/bin/bash
set -eu
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
make -C "${ORFS_FLOW:?}" DESIGN_CONFIG="$PWD/config.mk" BENCH_RTL="$PWD/design.v" \
  BENCH_SDC="$PWD/constraint.sdc" WORK_HOME="$work/flow" NUM_CORES=2 finish metadata-generate
cp "$work"/flow/reports/asap7/fabric/base/metadata.json physical.json
