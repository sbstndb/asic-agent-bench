"""Add optional timing predictions and saturated-stream metrics to the v1 run."""
import json
from pathlib import Path
import subprocess
import sys

work, output = map(Path, sys.argv[1:])
rows = [tuple(map(int, line.split())) for line in (work / "events").read_text().splitlines()]
metrics = json.loads(output.read_text())
assert len(rows) == metrics["tiles"]
n = len(rows)
span = rows[-1][2] - rows[0][2]
assert span > 0
metrics.update(
    pipeline_version="1.1",
    stream_cycles=rows[-1][2],
    mean_input_interval=(rows[-1][1] - rows[0][1]) / (n - 1),
    mean_output_interval=span / (n - 1),
    tiles_per_cycle=(n - 1) / span,
    peak_outstanding=max(row[3] for row in rows),
    timing_model="absent",
)
if Path("timing.hpp").is_file():
    try:
        exe = work / "predict"
        subprocess.run(["g++", "-std=c++17", "-I.", "/tests/predict.cpp", "-o", exe],
                       timeout=20, check=True)
        modes = "".join(f"{r[0]}\n" for r in rows)
        result = subprocess.run([exe], input=modes, stdout=subprocess.PIPE, text=True,
                                timeout=2, check=True)
        pred = list(map(int, result.stdout.split()))
        if len(pred) != n or any(not 0 <= t <= 20000 for t in pred):
            raise ValueError("invalid predictions")
        errors = [abs(p - r[2]) for p, r in zip(pred, rows)]
        metrics.update(timing_model="measured", completion_mae=sum(errors)/n,
                       completion_max_error=max(errors))
    except (ValueError, subprocess.SubprocessError, OSError):
        metrics.update(timing_model="invalid")
output.write_text(json.dumps(metrics, indent=2) + "\n")
print(metrics)
