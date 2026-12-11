"""Check the independently routed design's timing and detailed routing status."""
import json
import math
from pathlib import Path
import sys

metrics = json.loads(Path(sys.argv[1]).read_text())
if metrics["detailedroute__route__drc_errors"] != 0:
    raise SystemExit("detailed-routing errors")
for mode in ("setup", "hold"):
    slack = metrics[f"finish__timing__{mode}__ws"]
    if not math.isfinite(slack) or slack < 0:
        raise SystemExit(f"negative or non-finite {mode} slack: {slack}")
