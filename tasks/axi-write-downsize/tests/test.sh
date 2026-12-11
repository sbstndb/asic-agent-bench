#!/usr/bin/env bash
set -eu
mkdir -p /logs/verifier
echo 0 > /logs/verifier/reward.txt
cd /workspace
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
iverilog -g2012 -s tb -o "$tmp/sim" axi_write_downsize.sv /tests/tb.sv
vvp "$tmp/sim"
yosys -Q -q -p 'read_verilog -sv axi_write_downsize.sv; hierarchy -check -top axi_write_downsize; proc; opt; check -assert'
echo 1 > /logs/verifier/reward.txt
