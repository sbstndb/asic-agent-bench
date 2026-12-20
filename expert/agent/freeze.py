"""Generate controller-only cases once. Retain the printed digest separately."""
import argparse
import hashlib
from pathlib import Path
import secrets
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "programs"))
from generate import generate


def digest(root):
    files = sorted(root.iterdir())
    if any(not f.is_file() or f.is_symlink() for f in files):
        raise ValueError("Unexpected holdout entry")
    h = hashlib.sha256()
    for f in files:
        h.update(f.name.encode() + b"\0" + hashlib.sha256(f.read_bytes()).digest())
    return h.hexdigest()


def freeze(root):
    root.mkdir(mode=0o700)
    generate(root, secrets.randbits(128), 16)
    stalls = [(secrets.randbelow(192) + 32, secrets.randbelow(60) + 5) for _ in range(4)]
    (root / "stalls").write_text("".join(f"{start} {duration}\n" for start, duration in stalls))
    return digest(root)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination", type=Path)
    print(freeze(parser.parse_args().destination))
