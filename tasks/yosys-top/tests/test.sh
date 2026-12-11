#!/usr/bin/env bash
set -eu
mkdir -p /logs/verifier
echo 0 > /logs/verifier/reward.txt
cd /workspace
rm -f netlist.json
yosys -Q -q -s synth.ys
python3 - <<'CHECK'
import json
modules = json.load(open("netlist.json"))["modules"]
assert set(modules) == {"pulse"}
module = modules["pulse"]
assert set(module["ports"]) == {"clk", "d", "q"}
assert any(cell["type"] == "$_DFF_P_" for cell in module["cells"].values())
CHECK
echo 1 > /logs/verifier/reward.txt
