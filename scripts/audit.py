"""Index or extract workspace evidence retained for a local benchmark run."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import tarfile

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("run", type=Path)
parser.add_argument("--extract", nargs=2, metavar=("ID", "OUTPUT"))
args = parser.parse_args()
run = args.run.resolve(strict=True)


def digest(path):
    with path.open("rb") as source:
        return hashlib.file_digest(source, "sha256").hexdigest()


def read_json(path):
    return json.loads(path.read_text()) if path.is_file() else None


def relative(path):
    return path.relative_to(run).as_posix()


def reward(path):
    f = path / "reward.txt"
    return f.read_text().strip() if f.is_file() else None


def archive_entry(path, identifier, kind, expected_sha, **extra):
    if path.is_symlink() or not path.is_file():
        return dict(id=identifier, kind=kind, available=False, **extra)
    actual_sha = digest(path)
    return dict(id=identifier, kind=kind, available=True, file=relative(path),
                sha256=actual_sha, recorded_sha256=expected_sha,
                digest_matches=actual_sha == expected_sha, **extra)


trials = sorted(run.glob("jobs/*/*/result.json"))
workspaces = [
    p.parent / "artifacts/workspace" for p in trials
    if (p.parent / "artifacts/workspace").is_dir()
]
solutions = []
capture_log = run / "checkpoints/captures.tsv"
scores = {}
score_path = run / "replay/checkpoints.jsonl"
if score_path.is_file():
    for line in score_path.read_text().splitlines():
        item = json.loads(line)
        scores[item["checkpoint"]] = item
if capture_log.is_file():
    for line in capture_log.read_text().splitlines():
        stamp, cpu, sha = line.split()
        if not stamp.isdecimal() or not cpu.isdecimal() or not re.fullmatch(r"[a-f0-9]{64}", sha):
            parser.error("invalid checkpoint record")
        identifier = f"{stamp}-{sha}"
        archive = run / "checkpoints" / f"{identifier}.tar"
        solutions.append(archive_entry(
            archive, identifier, "periodic", sha, wall_seconds=int(stamp),
            cpu_seconds=int(cpu) / 1_000_000, independent_grade=scores.get(identifier),
        ))
def explicit_proposals(directory):
    if directory.is_symlink() or not directory.is_dir():
        return
    for archive in sorted(directory.glob("*.tar")):
        match = re.fullmatch(r"(\d+)-([a-f0-9]{64})", archive.stem)
        if not match:
            continue
        label = archive.with_suffix(".label")
        label_text = ""
        if label.is_file() and not label.is_symlink():
            with label.open(errors="replace") as source:
                label_text = source.read(256).strip()
        yield archive_entry(archive, archive.stem, "explicit", match[2],
                            guest_timestamp_ns=int(match[1]), label=label_text,
                            independent_grade=scores.get(archive.stem))


observed = run / "checkpoints/proposals"
proposals = {record["id"]: record for record in explicit_proposals(observed)}
for index, workspace in enumerate(workspaces):
    published = workspace / ".bench-submissions"
    files = []
    for path in sorted(workspace.rglob("*")):
        if path.is_symlink():
            files.append(dict(path=path.relative_to(workspace).as_posix(), symlink=path.readlink().as_posix()))
        elif path.is_file() and not path.is_relative_to(published):
            files.append(dict(path=path.relative_to(workspace).as_posix(), sha256=digest(path)))
    solutions.append(dict(id=f"final-{index+1}", kind="final", directory=relative(workspace),
                          files=files, independent_reward=reward(run / "grade")))
    for record in explicit_proposals(published):
        proposals.setdefault(record["id"], record)
solutions.extend(proposals.values())

if args.extract:
    identifier, destination = args.extract
    matches = [
        record for record in solutions
        if record["id"] == identifier and record.get("available") and record.get("digest_matches")
    ]
    if len(matches) != 1:
        parser.error("expected a unique available checkpoint with a matching digest")
    destination = Path(destination)
    destination.mkdir(parents=True, exist_ok=False)
    with tarfile.open(run / matches[0]["file"], "r") as source:
        source.extractall(destination, filter="data")
    print(destination)
else:
    # Preserve references to original transcripts rather than copying or
    # summarizing potentially significant tool and model outputs.
    evidence = set()
    for pattern in (
        "environment.json", "trial-status.json", "harbor.log", "qemu.log", "serial.log", "capture.log", "transport.log",
        "grade/*", "replay/*/grader.log", "replay/*/*.json", "replay/checkpoints.jsonl",
        "jobs/*/job.log", "jobs/*/result.json", "jobs/*/*/trial.log",
        "jobs/*/*/result.json", "jobs/*/*/exception.txt",
        "jobs/*/*/agent/**/*", "jobs/*/*/artifacts/manifest.json",
    ):
        evidence.update(p for p in run.glob(pattern) if p.is_file() and not p.is_symlink())
    audit = run / "audit"
    audit.mkdir(exist_ok=True)
    data = dict(
        run=read_json(run / "run.json"),
        provenance=read_json(run / "provenance.json"),
        solutions=solutions,
        evidence=[dict(file=relative(p), bytes=p.stat().st_size, sha256=digest(p))
                  for p in sorted(evidence)],
    )
    index = audit / "index.json"
    index.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n")
    print(index)
