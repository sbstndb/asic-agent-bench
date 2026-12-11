#!/usr/bin/env bash
set -euo pipefail
ulimit -c 0
mkdir -p /logs/verifier
echo 0 > /logs/verifier/reward.txt
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp /workspace/model.hpp "$work/"
cp /tests/check.cpp "$work/"
cp /workspace/tensor_core.v "$work/"
cd "$work"
timeout 90 verilator --sc --exe --build -j 1 -Wno-fatal --top-module tensor_core tensor_core.v check.cpp
timeout 15 ./obj_dir/Vtensor_core | tee trace.log
grep -qx PASS trace.log
echo 1 > /logs/verifier/reward.txt
