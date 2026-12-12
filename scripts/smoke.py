"""Verify the starting state fails and the reference solution passes."""
import argparse
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = """
bash /tests/test.sh && exit 40
test "$(cat /logs/verifier/reward.txt)" = 0 || exit 41
bash /solution/solve.sh || exit 42
bash /tests/test.sh || exit 43
test "$(cat /logs/verifier/reward.txt)" = 1 || exit 44
"""

parser = argparse.ArgumentParser(description=__doc__)
group = parser.add_mutually_exclusive_group()
group.add_argument("--lean", action="store_true", help="Run Lean bit-vector proofs")
group.add_argument("--systemc", action="store_true", help="Run the SystemC TLM exercises")
group.add_argument("--physical", action="store_true", help="Run the physical-tool exercises")
args = parser.parse_args()
kind = "lean" if args.lean else "physical" if args.physical else "systemc" if args.systemc else "rtl"
image = f"asic-agent-bench-{kind}:local"

for task in sorted((ROOT / "tasks").iterdir()):
    if not (task / "environment" / "Dockerfile").read_text().startswith(f"FROM {image}\n"):
        continue
    if not (task / "solution" / "solve.sh").exists():
        continue
    print(task.name, flush=True)
    limits = ["--cpus", "2", "--memory", "2g"] if args.systemc or args.lean else []
    subprocess.run(
        [
            "docker", "run", "--rm", *limits, "--network", "none", "--entrypoint", "bash",
            "-v", f"{task / 'environment' / 'workspace'}:/seed:ro",
            "-v", f"{task / 'tests'}:/tests:ro",
            "-v", f"{task / 'solution'}:/solution:ro",
            image, "-ec",
            "mkdir /workspace; cp -a /seed/. /workspace; " + SCRIPT,
        ],
        check=True,
        timeout=3600 if args.physical else 240 if args.systemc else 120,
    )
