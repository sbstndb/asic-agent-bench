"""Receive a guest tar stream without following paths back into the guest."""
from pathlib import Path, PurePosixPath
import sys
import tarfile

output, prefix = Path(sys.argv[1]), sys.argv[2]
output.mkdir(parents=True, exist_ok=True)
with tarfile.open(fileobj=sys.stdin.buffer, mode="r|*") as archive:
    for member in archive:
        parts = PurePosixPath(member.name).parts
        if not parts or parts[0] != prefix or ".." in parts:
            print(f"Skipped out-of-scope archive entry: {member.name!r}", file=sys.stderr)
            continue
        if any(part.startswith(".capture.") for part in parts):
            continue
        try:
            archive.extract(member, output, filter="data")
        except (tarfile.FilterError, OSError) as exc:
            print(f"Skipped {member.name!r}: {exc}", file=sys.stderr)
