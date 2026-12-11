"""Require a legal route with closed timing and area below the fixed baseline."""
import json
import math
from pathlib import Path
import sys

metrics = json.loads(Path(sys.argv[1]).read_text())
baseline = json.loads(Path(sys.argv[2]).read_text())
area = "finish__design__instance__area__stdcell"
for check in ("hold", "setup"):
    slack = metrics[f"finish__timing__{check}__ws"]
    if not math.isfinite(slack) or slack < 0:
        raise SystemExit(f"{check} timing did not close: {slack} ps")
if metrics["detailedroute__route__drc_errors"] != 0:
    raise SystemExit("detailed-route violations")
candidate_area = metrics[area]
if not math.isfinite(candidate_area) or not 0 < candidate_area < baseline[area]:
    raise SystemExit(f"expected area below {baseline[area]} µm², observed {candidate_area}")
print(f"qualified area: {candidate_area:.4f} µm² (baseline {baseline[area]:.4f} µm²)")
