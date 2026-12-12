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
(args.output / "instruction.md").write_text(
    read_brief(page)
    + "\nOptional: run `bench-submit [label]` to preserve an intermediate source proposal for review."
    + " The final workspace remains the official submission.\n"
)
shutil.copyfile(source / "task.toml", args.output / "task.toml")
environment = args.output / "environment"
shutil.copytree(source / "environment", environment, ignore=shutil.ignore_patterns("__pycache__", "*.pyc"))
shutil.copyfile(root / "scripts" / "bench-submit.sh", environment / "bench-submit.sh")
with (environment / "Dockerfile").open("a") as dockerfile:
    dockerfile.write("\nCOPY bench-submit.sh /usr/local/bin/bench-submit\n")
    dockerfile.write("RUN chmod 0755 /usr/local/bin/bench-submit\n")
tests = args.output / "tests"
tests.mkdir()
(tests / "test.sh").write_text(
    "#!/bin/bash\nmkdir -p /logs/verifier\necho 0 > /logs/verifier/reward.txt\n"
)
