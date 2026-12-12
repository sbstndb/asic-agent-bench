"""Summarize qualification checks. Use a prior results root to compare routed metrics."""
import argparse
import json
from pathlib import Path
import sys

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("directory", type=Path)
parser.add_argument("--prior", type=Path, help="Prior TASK/reference/physical.json files")
parser.add_argument("--tasks", nargs="+", help="Subset to report")
parser.add_argument("--controls", nargs="+", default=["reference", "starter", "mutant"])
args = parser.parse_args()
all_tasks = {p.parent.name for p in (Path(__file__).resolve().parents[1] / "tasks").glob("*/task.toml")}
keys = {
    "standard_cell_area_um2": "finish__design__instance__area__stdcell",
    "setup_slack_ps": "finish__timing__setup__ws",
    "hold_slack_ps": "finish__timing__hold__ws",
    "drc_errors": "detailedroute__route__drc_errors",
}
def physical(root, task):
    path = root / task / "reference/physical.json"
    if not path.is_file() or task == "sdc-generated-clock":
        return None
    data = json.loads(path.read_text())
    return {name: data[key] for name, key in keys.items()}

rows = []
for name in sorted(args.tasks or all_tasks):
    if name not in all_tasks:
        parser.error(f"unknown task {name}")
    row = {"task": name}
    for control in args.controls:
        path = args.directory / name / control / "control.json"
        if not path.is_file():
            row[control] = "missing"
            continue
        data = json.loads(path.read_text())
        if data["task"] != name or data["control"] != control:
            sys.exit(f"incorrect run identity in {path}")
        row[control] = "pass" if data["ok"] else "review"
    metrics = physical(args.directory, name)
    if metrics:
        row["physical"] = metrics
        if args.prior:
            previous = physical(args.prior, name)
            row["previous"] = previous
            row["metrics_match"] = previous == metrics
    rows.append(row)
counts = {c: sum(row[c] == "pass" for row in rows) for c in args.controls}
print(json.dumps({"tasks": len(rows), "controls_passed": counts, "rows": rows}, indent=2, allow_nan=False))
if any(v != len(rows) for v in counts.values()) or any(r.get("metrics_match") is False for r in rows):
    sys.exit(1)
