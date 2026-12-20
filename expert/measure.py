"""Reproduce the public development measurements, including a separate Ibex experiment."""
import argparse
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

here = Path(__file__).resolve().parent
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("sources", type=Path)
parser.add_argument("output", type=Path)
parser.add_argument("--physical", action="store_true", help="Also synthesize and floorplan both Ibex versions")
args = parser.parse_args()
root = args.sources.resolve()
subprocess.run([sys.executable, here / "prepare.py", "--check", root], check=True)
args.output.mkdir(parents=True, exist_ok=False)
image = subprocess.check_output(["docker", "image", "inspect", "--format", "{{.Id}}",
                                 "asic-agent-bench-systemc:local"], text=True).strip()
data = dict(revisions=json.loads((here / "sources.json").read_text()), image=image, probes={})


def probe(directory, name, label, expected):
    log = args.output / (label + ".log")
    with log.open("w") as stream:
        subprocess.run([here / "probe", directory, name], stdout=stream, stderr=subprocess.STDOUT,
                       check=True, timeout=600)
    lines = [line for line in log.read_text().splitlines() if
             line.startswith(("CPU workload=", "Ibex profile=", "AXI hot=", "AXI moving=", "Gemmini "))]
    if len(lines) != expected:
        sys.exit(f"Incomplete probe output in {log}")
    print(*lines, sep="\n", flush=True)
    data["probes"][label] = lines


for case, count in (("gemmini", 9), ("ibex", 3), ("cpu", 9), ("axi", 6)):
    probe(root, case, case, count)
with tempfile.TemporaryDirectory(dir=args.output) as work:
    variant = Path(work)
    for folder in ("rtl", "vendor"):
        shutil.copytree(root / "ibex" / folder, variant / "ibex" / folder, symlinks=True)
    path = variant / "ibex/rtl/ibex_prefetch_buffer.sv"
    source, changes = re.subn(r"NUM_REQS  = 2;", "NUM_REQS  = 3;", path.read_text())
    if changes != 1:
        sys.exit("Unexpected Ibex configuration")
    path.write_text(source)
    for case in ("ibex", "cpu"):
        probe(variant, case, case + "_three_requests", 9 if case == "cpu" else 3)
    if args.physical:
        for directory, label in ((root, "baseline"), (variant, "three_requests")):
            for stage in ("synth", "floorplan"):
                with (args.output / f"{label}-{stage}.log").open("w") as stream:
                    subprocess.run([here / "physical/run", directory, args.output / label, stage],
                                   stdout=stream, stderr=subprocess.STDOUT, check=True)
        report = subprocess.check_output([sys.executable, here / "physical/report.py",
                                          args.output / "baseline", args.output / "three_requests"])
        (args.output / "floorplan.json").write_bytes(report)
(args.output / "development.json").write_text(json.dumps(data, indent=2) + "\n")
