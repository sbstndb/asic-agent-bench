"""Recompute a candidate's score in a fresh, offline container."""
import argparse
import json
from pathlib import Path
import subprocess
import time

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("task", choices=sorted(p.name for p in (root / "tasks").iterdir()))
parser.add_argument("candidate", type=Path)
parser.add_argument("output", type=Path)
parser.add_argument("--tests", type=Path, help="Override with a grader directory held by the controller")
args = parser.parse_args()
task = root / "tasks" / args.task
tests = (args.tests or task / "tests").resolve(strict=True)
if not (tests / "test.sh").is_file():
    parser.error("grader directory must contain test.sh")
candidate = args.candidate.resolve(strict=True)
output = args.output.resolve()
output.mkdir(parents=True, exist_ok=False)
image = (task / "environment" / "Dockerfile").read_text().splitlines()[0].split()[1]
image_id = subprocess.check_output(
    ["docker", "image", "inspect", "--format", "{{.Id}}", image], text=True, timeout=30
).strip()
# Only submitted data is copied into the writable workspace. Tools, grader
# sources and the starting image come from the controller.
started = time.monotonic()
try:
    result = subprocess.run(
        [
            "docker", "run", "--rm", "--network", "none", "--memory", "8g",
            "--cpus", "2", "--pids-limit", "512", "--entrypoint", "/bin/bash",
            "-v", f"{candidate}:/candidate:ro",
            "-v", f"{tests}:/tests:ro",
            "-v", f"{output}:/logs/verifier",
            image_id, "-ec", "set -o pipefail; mkdir -p /workspace; tar -C /candidate --exclude=./.bench-submissions -cf - . | tar -C /workspace -xf -; bash /tests/test.sh",
        ],
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        timeout=3600,
    )
    (output / "grader.log").write_bytes(result.stdout)
    status = result.returncode
except subprocess.TimeoutExpired as failure:
    (output / "grader.log").write_bytes((failure.stdout or b"") + b"\nGrader timed out\n")
    status = 124
(output / "timing.json").write_text(json.dumps({
    "wall_seconds": time.monotonic() - started,
    "exit_status": status,
    "image": {"name": image, "id": image_id},
}, indent=2) + "\n")
raise SystemExit(status)
