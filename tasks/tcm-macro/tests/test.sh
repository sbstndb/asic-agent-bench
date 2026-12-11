#!/usr/bin/env bash
set -euo pipefail
mkdir -p /logs/verifier
echo 0 > /logs/verifier/reward.txt
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd /workspace
iverilog -g2012 -s tb -o "$work/sim" tcm_macro.sv /tests/tb.sv \
    "${ORFS_FLOW:?}/platforms/asap7/verilog/fakeram7_256x32.v"
vvp "$work/sim"
python3 /tests/placement.py placement.json "$work/macros.tcl"
make -C "$ORFS_FLOW" DESIGN_CONFIG=/tests/config.mk \
    BENCH_RTL=/workspace/tcm_macro.sv BENCH_SDC=/tests/constraint.sdc \
    BENCH_MACROS="$work/macros.tcl" WORK_HOME="$work/flow" NUM_CORES=2 finish metadata-generate
export BENCH_FINAL_ODB="$work/flow/results/asap7/tcm_macro/base/6_final.odb"
export BENCH_MACRO_REPORT=/logs/verifier/macros.tsv
"$ORFS_FLOW/../tools/install/OpenROAD/bin/openroad" -exit /tests/macros.tcl
cp "$work/flow/reports/asap7/tcm_macro/base/metadata.json" /logs/verifier/physical.json
python3 /tests/qualify.py /logs/verifier/physical.json
echo 1 > /logs/verifier/reward.txt
