"""Verify retained evidence and optionally write a private tool transcript."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import sys

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("campaign", type=Path)
parser.add_argument("--tools", type=Path, help="New local JSONL file for commands and responses")
args = parser.parse_args()
root = args.campaign.resolve(strict=True)


def checked_path(directory, name):
    path = directory / name
    if not path.resolve().is_relative_to(directory) or path.is_symlink():
        raise ValueError(f"unsafe evidence path {name}")
    return path


def verify(directory, record, name):
    path = checked_path(directory, name)
    with path.open("rb") as stream:
        actual = hashlib.file_digest(stream, "sha256").hexdigest()
    if actual != record["sha256"]:
        raise ValueError(f"digest mismatch for {name}")
    return path


def review(row, output):
    directory = checked_path(root, row["directory"]).resolve()
    index = json.loads((directory / "audit/index.json").read_text())
    trajectories = []
    for entry in index["evidence"]:
        path = verify(directory, entry, entry["file"])
        if path.name == "trajectory.json" and path.parent.name == "agent":
            trajectories.append(path)
    finals = checkpoints = 0
    for item in index["solutions"]:
        if item["kind"] == "final":
            workspace = checked_path(directory, item["directory"]).resolve(strict=True)
            for entry in item["files"]:
                if "symlink" in entry:
                    link = workspace / entry["path"]
                    if not link.parent.resolve().is_relative_to(workspace) or str(link.readlink()) != entry["symlink"]:
                        raise ValueError("changed symlink")
                else:
                    verify(workspace, entry, entry["path"])
            finals += 1
        else:
            if not item.get("digest_matches"):
                raise ValueError(f"missing or invalid archive {item['id']}")
            verify(directory, item, item["file"])
            checkpoints += 1
    calls = replies = 0
    for path in trajectories:
        for step in json.loads(path.read_text())["steps"]:
            observations = (step.get("observation") or {}).get("results") or []
            for call in step.get("tool_calls") or []:
                results = [r for r in observations if r.get("source_call_id") == call["tool_call_id"]]
                calls += 1
                replies += bool(results)
                if output:
                    event = dict(run=row["directory"], step=step["step_id"],
                                 time=step.get("timestamp"), call=call, results=results)
                    print(json.dumps(event), file=output)
    print(f"{row['directory']}  evidence={len(index['evidence'])}  archives={checkpoints}  "
          f"final={finals}  trajectories={len(trajectories)}  replies={replies}/{calls}")
    if not row.get("install_only") and finals != 1:
        raise ValueError("expected one final workspace")
    if row["harness"] != "oracle" and not row.get("install_only") and len(trajectories) != 1:
        raise ValueError("expected one agent trajectory")
    if replies != calls:
        raise ValueError("tool replies missing")


output = None
if args.tools:
    output = open(args.tools, "x", opener=lambda path, flags: os.open(path, flags, 0o600))
errors = 0
for line in (root / "runs.jsonl").read_text().splitlines():
    row = json.loads(line)
    try:
        review(row, output)
    except (OSError, ValueError, KeyError, TypeError) as error:
        print(f"{row['directory']}: {error}", file=sys.stderr)
        errors += 1
if output:
    output.close()
sys.exit(int(errors > 0))
