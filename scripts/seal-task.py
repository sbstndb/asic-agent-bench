"""Prepare the Harbor task sent to the agent VM."""
import argparse
from pathlib import Path
import shutil

from brief import read_brief

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("task", choices=sorted(x.name for x in (root / "tasks").iterdir()))
parser.add_argument("output", type=Path)
args = parser.parse_args()
source = root / "tasks" / args.task
args.output.mkdir(parents=True)
page = root / "docs" / "tasks" / (args.task + ".html")
(args.output / "instruction.md").write_text(read_brief(page))
shutil.copyfile(source / "task.toml", args.output / "task.toml")
shutil.copytree(source / "environment", args.output / "environment")
tests = args.output / "tests"
tests.mkdir()
(tests / "test.sh").write_text(
    "#!/bin/bash\nmkdir -p /logs/verifier\necho 0 > /logs/verifier/reward.txt\n"
)
