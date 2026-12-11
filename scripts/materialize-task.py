"""Write local Harbor instructions for a trusted oracle run."""
import argparse
from pathlib import Path

from brief import read_brief

root = Path(__file__).resolve().parents[1]
tasks = root / "tasks"
options = sorted(p.name for p in tasks.iterdir() if (p / "task.toml").is_file())
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("task", nargs="*", choices=options)
args = parser.parse_args()
for name in args.task or options:
    page = root / "docs" / "tasks" / (name + ".html")
    (tasks / name / "instruction.md").write_text(read_brief(page))
