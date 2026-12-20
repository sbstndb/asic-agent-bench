#!/usr/bin/env bash
set -euo pipefail
mkdir -p /logs/verifier
echo 0 > /logs/verifier/reward.txt
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
iverilog -g2012 -s tb -o sim /workspace/core.sv /tests/tb.sv
for program in sum control offset; do
    python3 /tests/prepare.py "/tests/$program.json" .
    vvp sim "+image=/tests/$program.hex" | tee "$program-fast.log"
    vvp sim "+image=/tests/$program.hex" +slow | tee "$program-delayed.log"
done
python3 - <<'PY'
import json
from pathlib import Path
results = {}
expected = {f"{p}-{mode}" for p in ("sum", "control", "offset") for mode in ("fast", "delayed")}
for path in sorted(Path(".").glob("*.log")):
    row, = [line.split()[1:] for line in path.read_text().splitlines() if line.startswith("RESULT ")]
    cycles, instructions = map(int, row)
    results[path.stem] = {"cycles": cycles, "instructions": instructions}
assert set(results) == expected, "Missing execution profile"
Path("/logs/verifier/functional.json").write_text(json.dumps(results, indent=2) + "\n")
PY
echo 1 > /logs/verifier/reward.txt
