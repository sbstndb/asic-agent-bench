#!/usr/bin/env bash
set -eu
mkdir -p /logs/verifier
echo 0 > /logs/verifier/reward.txt
cd /workspace
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
for settings in '1 3 5' '2 5 3' '3 6 11'; do
    read -r address write read <<< "$settings"
    iverilog -g2012 -s tb -Ptb.ADDR="$address" -Ptb.WHALF="$write" \
      -Ptb.RHALF="$read" -o "$tmp/sim" async_fifo.sv /tests/tb.sv
    vvp "$tmp/sim"
done
yosys -Q -q -p "read_verilog -sv async_fifo.sv; hierarchy -check -top async_fifo; proc; opt; check -assert; write_json $tmp/netlist.json"
python3 /tests/check_cdc.py "$tmp/netlist.json"
echo 1 > /logs/verifier/reward.txt
