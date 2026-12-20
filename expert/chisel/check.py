"""Simulate the pinned DMA tracker and require its byte-accounting mutant to fail."""
import argparse
import json
from pathlib import Path
import re
import subprocess
import tempfile

here = Path(__file__).resolve().parent
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("work", type=Path)
args = parser.parse_args()
rtl = (args.work / "tracker.sv").read_text()
if "firtool-1.62.0" not in rtl:
    raise SystemExit("Unexpected firtool version")


def simulate(folder):
    return subprocess.run([here / "simulate", folder], timeout=180, text=True,
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT)


valid = simulate(args.work)
(args.work / "simulation.log").write_text(valid.stdout)
pattern = r"^DMA profile=(\d+) commands=(\d+) bytes=(\d+) returns=(\d+) cycles=(\d+) blocked=(\d+)$"
rows = [dict(zip(("profile", "commands", "bytes", "returns", "cycles", "blocked"),
                 map(int, match))) for match in re.findall(pattern, valid.stdout, re.M)]
lengths = [1 + (i*157 + 1023) % 1024 for i in range(256)]
if (valid.returncode or [r["profile"] for r in rows] != [0, 1, 2] or
        any(r["commands"] != len(lengths) or r["bytes"] != sum(lengths) or
            r["returns"] != sum((n+63)//64 for n in lengths) for r in rows)):
    raise SystemExit("Unexpected tracker behaviour. See simulation.log")

# Discard remaining bytes on the first partial return to slot zero.
mutation = "cmds_0_bytes_left <= _cmds_bytes_left_T;"
if rtl.count(mutation) != 1:
    raise SystemExit("The mutation no longer matches the generated RTL")
with tempfile.TemporaryDirectory(dir=args.work) as temp:
    path = Path(temp)
    (path / "tracker.sv").write_text(rtl.replace(mutation, "cmds_0_bytes_left <= 11'd0;"))
    faulty = simulate(path)
    (args.work / "mutant.log").write_text(faulty.stdout)
    if not faulty.returncode or "Assertion failed" not in faulty.stdout or "completion" not in faulty.stdout:
        raise SystemExit("Expected a premature completion at the scoreboard. See mutant.log")
print(json.dumps({"profiles": rows, "early_completion_rejected": True}, indent=2))
