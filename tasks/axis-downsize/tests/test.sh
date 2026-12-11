#!/usr/bin/env bash
set -eu
mkdir -p /logs/verifier
echo 0 > /logs/verifier/reward.txt
cd /workspace
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
iverilog -g2012 -s tb -o "$tmp/sim" axis_downsize.v /tests/tb.sv
vvp "$tmp/sim"
yosys -Q -q -p 'read_verilog axis_downsize.v; synth -top axis_downsize; check -assert'
echo 1 > /logs/verifier/reward.txt
