"""Audit upstream program runs. No ranking score is assigned."""
import argparse
import json
from pathlib import Path
import re
from statistics import geometric_mean


def load(path, expected):
    rows = {}
    current = None
    with path.open() as stream:
        for line in stream:
            if line.startswith("RUN "):
                _, name, delay = line.split()
                current = (name.removesuffix(".hex"), int(delay))
                if current in rows:
                    raise ValueError(f"{path}: duplicate {current}")
                rows[current] = {}
            elif match := re.fullmatch(r"P99 cycles=(\d+) samples=(\d+)\n", line):
                if "p99" in rows[current] or not min(map(int, match.groups())):
                    raise ValueError(f"{path}: invalid latency for {current}")
                rows[current]["p99"] = int(match[1])
            elif match := re.fullmatch(r"(PASS|KERNEL) cycles=(\d+) requests=(\d+)\n", line):
                kind, cycles, requests = match.groups()
                row = rows[current]
                if kind in row or not min(int(cycles), int(requests)):
                    raise ValueError(f"{path}: invalid data for {current}")
                row[kind] = (int(cycles), int(requests))
            elif line.startswith("- ") and "system.sv:" in line and "Verilog $finish" in line:
                rows[current]["finished"] = True
    if set(rows) != expected:
        raise ValueError(f"{path}: incomplete or unexpected workload list")
    return rows


def valid(key, row):
    return "PASS" in row and "finished" in row and (not key[0].startswith("benchmarks-") or "KERNEL" in row)


def compare(ref, cand):
    failures = []
    kernels = []
    for key in sorted(ref):
        name, delay = key
        if not valid(key, cand[key]):
            failures.append([name, delay])
        elif name.startswith("benchmarks-"):
            cycles, requests = cand[key]["KERNEL"]
            before, original = ref[key]["KERNEL"]
            kernels.append(dict(program=name, latency=delay, cycles=cycles, requests=requests,
                                speedup=before/cycles, traffic_ratio=requests/original,
                                traffic_ok=10*requests <= 11*original, throughput_ok=10*before >= 9*cycles))
    return dict(passed=len(ref)-len(failures), total=len(ref), failures=failures,
                traffic_violations=sum(not k["traffic_ok"] for k in kernels),
                throughput_violations=sum(not k["throughput_ok"] for k in kernels),
                kernel_speedup=geometric_mean(k["speedup"] for k in kernels) if not failures else None,
                kernels=kernels)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("programs", type=Path)
    parser.add_argument("baseline", type=Path)
    parser.add_argument("candidates", type=Path, nargs="+")
    args = parser.parse_args()
    names = json.loads((args.programs / "sha256.json").read_text())
    if len(names) != 54 or len({n for n in names if n.startswith("benchmarks-")}) != 6:
        parser.error("Expected 48 ISA tests and six C kernels")
    keys = {(name, latency) for name in names for latency in (1, 3, 5)}
    ref = load(args.baseline, keys)
    if not all(valid(key, row) for key, row in ref.items()):
        parser.error("Baseline must pass all checks")
    print(json.dumps({str(p): compare(ref, load(p, keys)) for p in args.candidates}, indent=2))
