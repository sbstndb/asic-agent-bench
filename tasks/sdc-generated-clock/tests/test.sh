#!/usr/bin/env bash
set -eu
mkdir -p /logs/verifier
echo 0 > /logs/verifier/reward.txt
cd /workspace
cmp netlist.v /tests/netlist.v
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export ASIC_CROSSING="$work/setup.json"
export ASIC_HOLD="$work/hold.json"
export ASIC_EFFECTIVE_SDC="$work/effective.sdc"
"$ORFS_FLOW/../tools/install/OpenROAD/bin/openroad" -no_init -exit /tests/check.tcl
python3 /tests/qualify.py "$work"
echo 1 > /logs/verifier/reward.txt
