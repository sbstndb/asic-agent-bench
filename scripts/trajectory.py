"""Summarize independently graded checkpoints as a step series."""
import argparse
import csv
import json
import math
from pathlib import Path
import sys

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("checkpoints", type=Path, help="JSONL records with times and grader results")
parser.add_argument("--direction", choices=("min", "max"), default="max")
args = parser.parse_args()
writer = csv.writer(sys.stdout)
writer.writerow(("checkpoint", "wall_seconds", "cpu_seconds", "qualified", "quality", "best", "best_checkpoint"))
best = best_checkpoint = None
previous_wall = previous_cpu = 0.0
with args.checkpoints.open() as records:
    for line in records:
        if not line.strip():
            continue
        row = json.loads(line)
        wall, cpu = float(row["wall_seconds"]), float(row["cpu_seconds"])
        if not (math.isfinite(wall) and math.isfinite(cpu) and wall >= previous_wall and cpu >= previous_cpu):
            parser.error("checkpoint times must be finite and monotonically increasing")
        previous_wall, previous_cpu = wall, cpu
        qualified = row["qualified"]
        if not isinstance(qualified, bool):
            parser.error("qualified must be a boolean")
        value = None
        if qualified:
            value = float(row["quality"])
            if not math.isfinite(value):
                parser.error("qualified checkpoints require a finite quality")
            if best is None or (value < best if args.direction == "min" else value > best):
                best, best_checkpoint = value, row["checkpoint"]
        writer.writerow((row["checkpoint"], wall, cpu, qualified, value, best, best_checkpoint))
