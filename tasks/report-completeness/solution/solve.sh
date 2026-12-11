#!/usr/bin/env bash
set -eu
cd /workspace
cat > check_run.py <<'CODE'
from pathlib import Path
import json
import math
import sys

def valid_run(directory):
    status = json.loads((directory / 'status.json').read_text())
    data = json.loads((directory / 'metadata.json').read_text())
    area = data['area_um2']
    slack = data['setup_slack_ps']
    drc = data['drc_errors']
    return (
        status['state'] == 'completed'
        and type(area) in (int, float) and math.isfinite(area) and area > 0
        and type(slack) in (int, float) and math.isfinite(slack)
        and type(drc) is int and drc == 0
    )

try:
    raise SystemExit(0 if valid_run(Path(sys.argv[1])) else 1)
except (KeyError, OSError, TypeError, ValueError, OverflowError):
    raise SystemExit(1)
CODE
