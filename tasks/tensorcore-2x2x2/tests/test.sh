#!/usr/bin/env bash
set -eu
mkdir -p /logs/verifier
echo 0 > /logs/verifier/reward.txt
cd /workspace
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
iverilog -g2012 -s tb -o "$work/sim" tensor_core.v /tests/tb.sv
vvp "$work/sim"
test -x run-flow.sh
if [[ ${BENCH_RTL_ONLY:-0} == 1 ]]; then
    exit 0
fi
make -C "${ORFS_FLOW:?}" DESIGN_CONFIG=/tests/config.mk \
    BENCH_RTL=/workspace/tensor_core.v BENCH_SDC=/tests/constraint.sdc \
    WORK_HOME="$work/flow" NUM_CORES=2 finish metadata-generate
test -s "$work/flow/results/asap7/tensor_core_bench/base/6_final.odb"
cp "$work/flow/reports/asap7/tensor_core_bench/base/metadata.json" /logs/verifier/physical.json
python3 /tests/qualify.py /logs/verifier/physical.json
echo 1 > /logs/verifier/reward.txt
