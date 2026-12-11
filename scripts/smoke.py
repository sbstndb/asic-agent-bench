"""Verify the starting state fails and the reference solution passes."""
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

for task in sorted((ROOT / "tasks").iterdir()):
    if "-rtl:" not in (task / "environment" / "Dockerfile").read_text():
        continue
    if not (task / "solution" / "solve.sh").exists():
        continue
    print(task.name, flush=True)
    subprocess.run(
        [
            "docker", "run", "--rm", "--network", "none",
            "-v", f"{task / 'environment' / 'workspace'}:/seed:ro",
            "-v", f"{task / 'tests'}:/tests:ro",
            "-v", f"{task / 'solution'}:/solution:ro",
            "asic-agent-bench-rtl:local", "bash", "-ec",
            "mkdir /workspace; cp -a /seed/. /workspace; " + SCRIPT,
        ],
        check=True,
        timeout=120,
    )
