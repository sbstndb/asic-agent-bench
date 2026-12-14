"""Exercise 8x8 v1.1 qualification without running a physical flow."""
import json
from pathlib import Path
import runpy
import tempfile

task = Path(__file__).resolve().parents[1] / "tasks/crossbar-8x8"
public = task / "environment/workspace"
grader = task / "tests"
for file in ("constraint.sdc", "config.mk", "repair.tcl", "route-margin.tcl"):
    assert (grader / file).read_bytes() == (public / file).read_bytes()
assert (grader / "corners.tcl").read_text().startswith((public / "corners.tcl").read_text())
qualify = runpy.run_path(str(grader / "qualify.py"))["qualify"]

with tempfile.TemporaryDirectory() as tmp:
    path = Path(tmp) / "physical.json"
    timing = dict.fromkeys(("timing__setup__ws", "timing__hold__ws", "timing__setup__tns",
                            "timing__hold__tns", "timing__drv__max_slew", "timing__drv__max_cap",
                            "timing__drv__setup_violation_count", "timing__drv__hold_violation_count"), 0)
    physical = {"finish__" + key: value for key, value in timing.items()}
    physical["detailedroute__route__drc_errors"] = 0
    corner = dict(timing, coverage=1, flow__errors__count=0)
    reports = {path: physical, path.with_name("SS.json"): corner, path.with_name("FF.json"): corner}
    for report, data in reports.items():
        report.write_text(json.dumps(data))
    assert not qualify(path)
    for report, data in reports.items():
        for key in data:
            for bad in (-1 if key.endswith(("ws", "tns")) else 1 - data[key], None, float("nan")):
                report.write_text(json.dumps({**data, key: bad}))
                assert qualify(path), (report, key, bad)
        report.write_text(json.dumps(data))
        assert not qualify(path)
print("8x8 corner checks passed on synthetic reports")
