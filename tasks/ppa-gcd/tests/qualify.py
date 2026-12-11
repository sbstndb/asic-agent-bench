"""Check route legality and relative timing with a fixed ASAP7 flow."""
import json
import math
from pathlib import Path
import sys

metrics, baseline = [json.loads(Path(path).read_text()) for path in sys.argv[1:]]
if metrics["detailedroute__route__drc_errors"] != 0:
    raise SystemExit("detailed-routing errors")
for mode in ("setup", "hold"):
    key = f"finish__timing__{mode}__ws"
    if not math.isfinite(metrics[key]) or metrics[key] < baseline[key] - 0.1:
        raise SystemExit(f"{mode} slack regressed: {metrics[key]} vs {baseline[key]}")
area_key = "finish__design__instance__area__stdcell"
area = metrics[area_key]
if not math.isfinite(area) or area <= 0:
    raise SystemExit("invalid standard-cell area")
print(json.dumps({"stdcell_area_um2": area, "area_ratio": area / baseline[area_key]}))
