"""Publish public profiles only. Arguments are the pilot and ORFS parent directories."""
import hashlib
import json
from scoring import validate_plan
from pathlib import Path
import sys

pilots, physical = map(Path, sys.argv[1:])
data = {}
for kind, count in (("dma", 5), ("bank", 6), ("batch", 18)):
    root = pilots / kind
    plan = (root / "plan.json").read_bytes()
    validate_plan(json.loads(plan))
    digest = hashlib.sha256(plan).hexdigest()
    if data.setdefault("plan_sha256", digest) != digest:
        raise ValueError("Mixed campaigns")
    public, = json.loads((root / "public/environment/bench/public.json").read_text())
    if len(public) != count or any(r["cycles"] <= 0 for r in public.values()):
        raise ValueError(f"Incomplete {kind} calibration")
    for row in public.values():
        row.pop("hist", None)
    data[kind] = public

data["floor"] = {}
for block in ("dma", "mesh4"):
    folder = physical / f"gppa-{block}" / "logs/asap7" / block / "base"
    metrics = json.loads((folder / "2_1_floorplan.json").read_text())
    data["floor"][block] = dict(
        area=metrics["floorplan__design__instance__area__stdcell"],
        setup=metrics["floorplan__timing__setup__ws"],
        hold=metrics["floorplan__timing__hold__ws"],
    )
    if (folder / "6_report.json").is_file():
        route = json.loads((folder / "5_2_route.json").read_text())
        final = json.loads((folder / "6_report.json").read_text())
        data.setdefault("routed", {})[block] = dict(
            area=final["finish__design__instance__area__stdcell"],
            setup=final["finish__timing__setup__ws"],
            hold=final["finish__timing__hold__ws"],
            violations=route["detailedroute__route__drc_errors"],
        )
print(json.dumps(data, indent=2))
