"""Prepare the Harbor task sent to the agent VM."""
import argparse
from pathlib import Path
import shutil

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("task", choices=sorted(x.name for x in (root / "tasks").iterdir()))
parser.add_argument("output", type=Path)
args = parser.parse_args()
source = root / "tasks" / args.task
args.output.mkdir(parents=True)
for name in ("instruction.md", "task.toml"):
    shutil.copyfile(source / name, args.output / name)
shutil.copytree(source / "environment", args.output / "environment")
tests = args.output / "tests"
tests.mkdir()
(tests / "test.sh").write_text(
    "#!/bin/bash\nmkdir -p /logs/verifier\necho 0 > /logs/verifier/reward.txt\n"
)
