#!/usr/bin/env bash
set -eu
mkdir -p /logs/verifier
echo 0 > /logs/verifier/reward.txt
cd /workspace
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
iverilog -g2012 -s tb -o "$tmp/sim" packet_source.v /tests/tb.sv
    vvp "$tmp/sim"
echo 1 > /logs/verifier/reward.txt
