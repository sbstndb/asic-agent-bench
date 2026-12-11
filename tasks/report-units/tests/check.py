import json
from pathlib import Path
import subprocess
import tempfile

with tempfile.TemporaryDirectory() as work:
    report = Path(work) / "report.json"
    cases = [
        ({"area_um2": 1_100_000, "slack_ps": -10, "wirelength_um": 800}, {"area_mm2": 1.1, "slack_ns": -0.01, "wirelength_mm": 0.8}),
        ({"area_um2": 0, "slack_ps": 0, "wirelength_um": 0}, {"area_mm2": 0, "slack_ns": 0, "wirelength_mm": 0}),
        ({"area_um2": True, "slack_ps": 0, "wirelength_um": 0}, None),
        ({"area_um2": 9, "slack_ps": float("inf"), "wirelength_um": 0}, None),
        ({"area_um2": 9, "slack_ps": 1}, None),
    ]
    for data, expected in cases:
        report.write_text(json.dumps(data))
        run = subprocess.run(["python3", "report.py", str(report)], capture_output=True)
        if expected is None:
            assert run.returncode != 0, data
        else:
            assert run.returncode == 0, run.stderr
            assert json.loads(run.stdout) == expected, data
