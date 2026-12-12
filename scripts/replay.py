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

from proof_progress import proof_metrics
from workspace_archive import workspace_filter

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("task")
parser.add_argument("captures", type=Path)
parser.add_argument("results", type=Path)
parser.add_argument("--physical-metric", help="Metric key from the independently generated physical.json")
parser.add_argument("--tests", type=Path, help="Use a grader held by the controller")
args = parser.parse_args()
args.results.mkdir(parents=True, exist_ok=False)
grade = Path(__file__).with_name("grade.py")


def observed_entries(directory, filename, kind):
    index = directory / filename
    if not index.is_file():
        return
    for line in index.read_text().splitlines():
        stamp, cpu, identifier = line.split()
        if kind == "periodic":
            identifier = f"{stamp}-{identifier}"
        key = re.fullmatch(r"(\d+)-([a-f0-9]{64})", identifier)
        if not stamp.isdecimal() or not cpu.isdecimal() or not key:
            parser.error(f"{index}: invalid checkpoint record")
        yield int(stamp), int(cpu), identifier, key[2], kind, directory / f"{identifier}.tar"


entries = sorted(
    list(observed_entries(args.captures, "captures.tsv", "periodic"))
    + list(observed_entries(args.captures / "proposals", "observed.tsv", "explicit"))
)
graded = {}
with (args.results / "checkpoints.jsonl").open("x") as output:
    for stamp, cpu, checkpoint, digest, kind, source in entries:
        with source.open("rb") as stream:
            if hashlib.file_digest(stream, "sha256").hexdigest() != digest:
                parser.error(f"{checkpoint}: archive digest mismatch")
        if digest not in graded:
            report = args.results / checkpoint
            with tempfile.TemporaryDirectory() as workspace:
                with tarfile.open(source) as archive:
                    archive.extractall(workspace, filter=workspace_filter)
                command = [sys.executable, grade, args.task, workspace, report]
                if args.tests:
                    command.extend(["--tests", args.tests])
                result = subprocess.run(command)
            reward = report / "reward.txt"
            qualified = result.returncode == 0 and reward.is_file() and reward.read_text().strip() == "1"
            verdict = {"qualified": qualified, "grader_directory": report.name}
            verdict.update(proof_metrics(report))
            if qualified:
                verdict["quality"] = (
                    json.loads((report / "physical.json").read_text())[args.physical_metric]
                    if args.physical_metric else 1
                )
            graded[digest] = verdict
        record = {
            "checkpoint": checkpoint,
            "wall_seconds": stamp,
            "cpu_seconds": cpu / 1_000_000,
            "kind": kind,
            **graded[digest],
        }
        print(json.dumps(record), file=output, flush=True)
