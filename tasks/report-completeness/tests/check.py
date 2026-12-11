import json
from pathlib import Path
import subprocess
import tempfile

valid = {"area_um2": 1.5, "setup_slack_ps": -7, "drc_errors": 0}
with tempfile.TemporaryDirectory() as work:
    cases = [
        ("completed", valid, True),
        ("running", valid, False),
        (None, valid, False),
        ("completed", None, False),
        ("completed", {**valid, "drc_errors": 1}, False),
        ("completed", {**valid, "drc_errors": False}, False),
        ("completed", {**valid, "area_um2": 0}, False),
        ("completed", {**valid, "setup_slack_ps": float("inf")}, False),
    ]
    for index, (state, data, success) in enumerate(cases):
        path = Path(work) / str(index)
        path.mkdir()
        if state is not None:
            (path / "status.json").write_text(json.dumps({"state": state}))
        if data is not None:
            (path / "metadata.json").write_text(json.dumps(data))
        run = subprocess.run(["python3", "check_run.py", str(path)])
        assert (run.returncode == 0) == success, (state, data)
