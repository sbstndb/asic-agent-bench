"""Regrade captured workspace archives and emit trajectory records."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import tarfile
import tempfile

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("task")
parser.add_argument("captures", type=Path)
parser.add_argument("results", type=Path)
parser.add_argument("--physical-metric", help="Metric key from the independently generated physical.json")
parser.add_argument("--tests", type=Path, help="Use a grader held by the controller")
args = parser.parse_args()
args.results.mkdir(parents=True, exist_ok=False)
grade = Path(__file__).with_name("grade.py")
with (args.results / "checkpoints.jsonl").open("x") as output:
    for line in (args.captures / "captures.tsv").read_text().splitlines():
        stamp, cpu, digest = line.split()
        if not stamp.isdecimal() or not cpu.isdecimal() or not re.fullmatch(r"[a-f0-9]{64}", digest):
            parser.error("invalid checkpoint record")
        checkpoint = f"{stamp}-{digest}"
        report = args.results / checkpoint
        source = args.captures / f"{checkpoint}.tar"
        with source.open("rb") as stream:
            if hashlib.file_digest(stream, "sha256").hexdigest() != digest:
                parser.error(f"{checkpoint}: archive digest mismatch")
        with tempfile.TemporaryDirectory() as workspace:
            with tarfile.open(source) as archive:
                archive.extractall(workspace, filter="data")
            command = [sys.executable, grade, args.task, workspace, report]
            if args.tests:
                command.extend(["--tests", args.tests])
            result = subprocess.run(command)
        reward = report / "reward.txt"
        qualified = result.returncode == 0 and reward.is_file() and reward.read_text().strip() == "1"
        record = {
            "checkpoint": checkpoint,
            "wall_seconds": int(stamp),
            "cpu_seconds": int(cpu) / 1_000_000,
            "qualified": qualified,
        }
        if qualified:
            record["quality"] = (
                json.loads((report / "physical.json").read_text())[args.physical_metric]
                if args.physical_metric else 1
            )
        print(json.dumps(record), file=output, flush=True)
