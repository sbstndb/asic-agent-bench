#!/usr/bin/env bash
set -eu
mkdir -p /logs/verifier
echo 0 > /logs/verifier/reward.txt
cd /workspace
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
iverilog -g2012 -s tb -o "$tmp/sim" sram_ecc.sv /tests/tb.sv
vvp "$tmp/sim"
yosys -Q -q -p 'read_verilog -sv sram_ecc.sv; hierarchy -check -top sram_ecc; proc; opt; check -assert'
echo 1 > /logs/verifier/reward.txt
