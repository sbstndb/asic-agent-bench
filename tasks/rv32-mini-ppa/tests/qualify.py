"""Qualify the cycle budget and independently routed RV32 area."""
import argparse
import json
import math
from pathlib import Path

parser = argparse.ArgumentParser(description=__doc__)
group = parser.add_mutually_exclusive_group(required=True)
group.add_argument("--functional", type=Path)
group.add_argument("--physical", type=Path)
args = parser.parse_args()
baseline = json.loads(Path(__file__).with_name("baseline.json").read_text())

if args.functional:
    runs = json.loads(args.functional.read_text())
    for name, limit in baseline["cycles"].items():
        cycles = runs[name]["cycles"]
        if type(cycles) is not int or not 0 < cycles <= limit:
            raise SystemExit(f"{name}: {cycles} cycles exceeds baseline {limit}")
else:
    report = json.loads(args.physical.read_text())
    if report["detailedroute__route__drc_errors"] != 0:
        raise SystemExit("detailed-routing errors")
    for mode in ("setup", "hold"):
        slack = report[f"finish__timing__{mode}__ws"]
        if not math.isfinite(slack) or slack < 0:
            raise SystemExit(f"negative or non-finite {mode} slack: {slack}")
    area = report["finish__design__instance__area__stdcell"]
    if not math.isfinite(area) or not 0 < area < baseline["stdcell_area_um2"]:
        raise SystemExit(f"standard-cell area {area} is not below the baseline")
