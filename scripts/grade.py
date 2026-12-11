"""Recompute a candidate's score in a fresh, offline container."""
import argparse
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("task", choices=sorted(p.name for p in (root / "tasks").iterdir()))
parser.add_argument("candidate", type=Path)
parser.add_argument("output", type=Path)
args = parser.parse_args()
task = root / "tasks" / args.task
candidate = args.candidate.resolve(strict=True)
output = args.output.resolve()
output.mkdir(parents=True, exist_ok=False)
image = (task / "environment" / "Dockerfile").read_text().splitlines()[0].split()[1]
# Only submitted data is copied into the writable workspace. Tools, grader
# sources and the starting image come from the controller.
try:
    result = subprocess.run(
        [
            "docker", "run", "--rm", "--network", "none", "--memory", "8g",
            "--cpus", "2", "--pids-limit", "512", "--entrypoint", "/bin/bash",
            "-v", f"{candidate}:/candidate:ro",
            "-v", f"{task / 'tests'}:/tests:ro",
            "-v", f"{output}:/logs/verifier",
            image, "-ec", "mkdir -p /workspace; cp -a /candidate/. /workspace; bash /tests/test.sh",
        ],
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        timeout=3600,
    )
    (output / "grader.log").write_bytes(result.stdout)
    raise SystemExit(result.returncode)
except subprocess.TimeoutExpired as failure:
    (output / "grader.log").write_bytes((failure.stdout or b"") + b"\nGrader timed out\n")
    raise SystemExit(124)
