#!/usr/bin/env bash
set -euo pipefail
ulimit -c 0
mkdir -p /logs/verifier
echo 0 > /logs/verifier/reward.txt
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp /workspace/model.hpp "$work/"
cp /tests/check.cpp "$work/"
cp /tests/scratchpad.hpp "$work/"
cp /workspace/dma.v "$work/"
cd "$work"
timeout 90 verilator --sc --exe --build -j 1 -Wno-fatal --top-module dma dma.v check.cpp
timeout 15 ./obj_dir/Vdma | tee trace.log
grep -qx PASS trace.log
timeout 30 yosys -p "read_verilog dma.v; synth -top dma; stat" > area.log
grep -E "Number of cells:|[0-9]+ cells" area.log | tail -1
python3 /tests/metrics.py
echo 1 > /logs/verifier/reward.txt
