#!/bin/bash
set -euo pipefail
mkdir -p /logs/verifier
echo 0 > /logs/verifier/reward.txt
cd /workspace
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
ram="${ORFS_FLOW:?}/platforms/asap7/verilog/fakeram7_256x32.v"
iverilog -g2012 -s bridge -o "$work/network" design.v /tests/system.v "$ram" /tests/bridge.sv
timeout 600 python3 /tests/measure.py "$work/network"
test -s report.md
iverilog -g2012 -s tb -o "$work/check" design.v /tests/system.v "$ram" tb.sv
timeout 30 vvp "$work/check"
"$ORFS_FLOW/../tools/install/yosys/bin/yosys" -q -p 'read_verilog design.v; hierarchy -check -top crossbar; proc; check -assert'
if [[ ${BENCH_RTL_ONLY:-0} == 1 ]]; then exit 0; fi
bash /tests/route.sh
echo 1 > /logs/verifier/reward.txt
