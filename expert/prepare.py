"""Fetch pinned development trees. Never switch or clean an existing checkout."""
import argparse
import json
from pathlib import Path
import subprocess

sources = json.loads(Path(__file__).with_name("sources.json").read_text())
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("root", type=Path)
parser.add_argument("--check", action="store_true", help="offline integrity check")
args = parser.parse_args()
for name, (repo, sha) in sources.items():
    path = args.root / name
    git = ["git", "-C", str(path)]
    if not path.exists() and not args.check:
        path.mkdir(parents=True)
        subprocess.run(git + ["init", "-q"], check=True)
        subprocess.run(git + ["fetch", "--depth=1", f"https://github.com/{repo}.git", sha], check=True)
        subprocess.run(git + ["checkout", "--detach", sha], check=True)
    if not (path / ".git").is_dir():
        parser.error(f"Missing checkout at {path}")
    if subprocess.check_output(git + ["rev-parse", "HEAD"], text=True).strip() != sha:
        parser.error(f"{path} expected revision {sha}")
    if subprocess.check_output(git + ["status", "--porcelain", "--ignored"]):
        parser.error(f"{path} must be a clean baseline")
    print(name, sha)
