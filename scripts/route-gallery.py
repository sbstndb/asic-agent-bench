"""Publish routing geometry after matching an ORFS run to its independent grade.

Run from repository root with --help. Use the original physical image.
Only polygons, dimensions, aggregate metrics and provenance are exported.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("task")
parser.add_argument("campaign", help="campaign kind from docs/results.json")
parser.add_argument("grade", type=Path, help="independent grade directory")
parser.add_argument("report", type=Path, help="ORFS metadata.json or regenerated physical.json")
parser.add_argument("layout", type=Path, help="directory with 6_final.gds and 6_final.def")
parser.add_argument("--replayed", action="store_true", help="layout regenerated from the final submission")
args = parser.parse_args()
task, campaign = args.task, args.campaign
if not all(re.fullmatch(r"[a-z0-9-]+", x) for x in (task, campaign)):
    parser.error("invalid identifier")
db = json.loads(Path("docs/results.json").read_text())
series, = (c for c in db["campaigns"] if c["kind"] == campaign)
run, = (r for r in series["runs"] if r["task"] == task)
grade = json.loads((args.grade / "physical.json").read_text())
report = json.loads(args.report.read_text())
keys = {
    "area_um2": "finish__design__instance__area__stdcell",
    "setup_ps": "finish__timing__setup__ws",
    "hold_ps": "finish__timing__hold__ws",
    "drc_errors": "detailedroute__route__drc_errors",
    "wire_um": "detailedroute__route__wirelength",
    "vias": "detailedroute__route__vias",
    "die_um2": "finish__design__die__area",
}
if run["verdict"] != "Valid" or not run.get("physical_result"):
    parser.error("a passing physical run is required")
for field, key in keys.items():
    if report[key] != grade[key] or run["physical_result"].get(field, grade[key]) != grade[key]:
        parser.error(f"metric mismatch for {key}")
image = json.loads((args.grade / "timing.json").read_text())["image"]["id"]
if not re.fullmatch(r"sha256:[0-9a-f]{64}", image):
    parser.error("invalid image digest")
layout = args.layout.resolve()
with (layout / "6_final.def").open() as source:
    top = next(line.split()[1] for line in source if line.startswith("DESIGN "))
script = Path(__file__).with_name("export-route.py").resolve()
data = json.loads(subprocess.check_output([
    "docker", "run", "--rm", "--network", "none", "--memory", "2g", "--cpus", "1",
    "-v", f"{layout}:/data:ro", "-v", f"{script}:/export.py:ro", "--entrypoint", "bash", image,
    "-ec", 'python3 /export.py /data/6_final.gds /data/6_final.def "$ORFS_FLOW/platforms/asap7/KLayout/asap7.lyp" "$1"',
    "export", top], timeout=120))
x, y, right, upper = data["die_um"]
width, height = right-x, upper-y
if abs(width*height - grade[keys["die_um2"]]) > 0.001*width*height:
    parser.error("die area does not match grade")
# Coordinates stay in integer GDS database units. Four values represent
# opposite corners of a box. Other polygons use flattened vertex pairs.
def pack(points):
    if len(points) == 4 and len({p[0] for p in points}) == len({p[1] for p in points}) == 2:
        return points[0] + points[2]
    return [v for pair in points for v in pair]

data["layers"] = {k: [pack(p) for p in v] for k, v in data["layers"].items()}
data["macros"] = []
if task in {"tcm-macro", "crossbar-4x4", "crossbar-8x8"}:
    data["macros"] = [list(map(float, s.split()[1:])) for s in
                      (args.grade / "macros.tsv").read_text().splitlines()]
    if len(data["macros"]) != (16 if task == "crossbar-8x8" else 4):
        parser.error("incorrect number of macro outlines")
payload = json.dumps(data, separators=(",", ":"), allow_nan=False).encode()
coverage_script = Path(__file__).with_name("route-coverage.py").resolve()
coverage = json.loads(subprocess.check_output([
    "docker", "run", "--rm", "-i", "--network", "none", "--memory", "2g", "--cpus", "1",
    "-v", f"{coverage_script}:/coverage.py:ro", "--entrypoint", "python3", image, "/coverage.py"],
    input=payload, timeout=120))
out = Path("docs/assets/routes")
out.mkdir(exist_ok=True)
filename = f"{task}-{campaign}.json"
(out / filename).write_bytes(payload)
index = out / "index.json"
entries = json.loads(index.read_text()) if index.exists() else {}
entries.setdefault(task, {})[campaign] = dict(
    metal_pct=coverage, file=filename, source="replay" if args.replayed else "archive",
    width=width, height=height, wire_um=grade[keys["wire_um"]], vias=grade[keys["vias"]],
    sha256=hashlib.sha256(payload).hexdigest(),
    gds_sha256=hashlib.sha256((layout / "6_final.gds").read_bytes()).hexdigest())
index.write_text(json.dumps(entries, indent=2, sort_keys=True) + "\n")
