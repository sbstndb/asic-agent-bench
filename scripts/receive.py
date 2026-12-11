"""Receive a guest tar stream within a dedicated controller-owned directory."""
from pathlib import Path, PurePosixPath
import sys
import tarfile

output, prefix = Path(sys.argv[1]), sys.argv[2]
destination = output / prefix
destination.mkdir(parents=True, exist_ok=False)
with tarfile.open(fileobj=sys.stdin.buffer, mode="r|*") as archive:
    for member in archive:
        parts = PurePosixPath(member.name).parts
        if not parts or parts[0] != prefix or ".." in parts:
            print(f"Skipped out-of-scope archive entry: {member.name!r}", file=sys.stderr)
            continue
        if len(parts) == 1 or any(part.startswith(".capture.") for part in parts):
            continue
        # The archive boundary is the exported directory, so an artifact
        # cannot link to the controller's neighboring index or logs.
        name = PurePosixPath(*parts[1:]).as_posix()
        if member.islnk():
            target = PurePosixPath(member.linkname).parts
            if len(target) < 2 or target[0] != prefix or ".." in target:
                print(f"Skipped out-of-scope hardlink: {member.name!r}", file=sys.stderr)
                continue
            member = member.replace(linkname=PurePosixPath(*target[1:]).as_posix())
        try:
            archive.extract(member.replace(name=name), destination, filter="data")
        except (tarfile.FilterError, OSError) as exc:
            print(f"Skipped {member.name!r}: {exc}", file=sys.stderr)
