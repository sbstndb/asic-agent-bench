#!/usr/bin/env bash
set -eu
cd /workspace
cat > report.py <<'CODE'
import json
import math
from pathlib import Path
import sys

data = json.loads(Path(sys.argv[1]).read_text())
fields = {
    "area_um2": ("area_mm2", 1_000_000),
    "slack_ps": ("slack_ns", 1_000),
    "wirelength_um": ("wirelength_mm", 1_000),
}
result = {}
for key, (out, scale) in fields.items():
    value = data[key]
    if type(value) not in (int, float) or not math.isfinite(value):
        raise SystemExit(f"invalid value for {key}")
    result[out] = value / scale
print(json.dumps(result, allow_nan=False))
CODE
