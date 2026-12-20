"""Public feedback on real programs and generated differential checks."""

from pathlib import Path
import subprocess
import sys
import tempfile
from compare import compare, load, valid


def main():
    directory = Path("/programs")
    keys = {(p.stem, delay) for p in directory.glob("*.hex") for delay in (1, 3, 5)}
    if not keys:
        sys.exit("Empty program set")
    with tempfile.TemporaryDirectory() as work:
        log = Path(work) / "simulation.log"
        with log.open("w") as stream:
            result = subprocess.run(["bash", "/suite/run.sh"], stdout=stream, stderr=subprocess.STDOUT)
        try:
            rows = load(log, keys)
        except (ValueError, KeyError):
            print(log.read_text()[-2500:])
            raise
        for key in sorted(keys):
            if not valid(key, rows[key]):
                print("Failed", *key)
        if result.returncode or any(not valid(k, rows[k]) for k in keys):
            print(log.read_text()[-1500:])
            sys.exit("Program regression or simulator failure")
        print(f"Completed {len(keys)} cases")
        if not (directory / "reference.log").exists():
            return
        ref = load(directory / "reference.log", keys)
        if not all(valid(k, ref[k]) for k in keys):
            sys.exit("Invalid program baseline")
        report = compare(ref, rows)
        failed = False
        for item in report["kernels"]:
            k = item["program"], item["latency"]
            c, r = ref[k]["KERNEL"]
            nc, nr = rows[k]["KERNEL"]
            p, np = ref[k]["p99"], rows[k]["p99"]
            ok = item["traffic_ok"] and item["throughput_ok"] and 10*np <= 11*p
            print(*k, f"cycles {c}->{nc} requests {r}->{nr} max {11*r//10} p99 {p}->{np}",
                  "OK" if ok else "REGRESSION")
            failed |= not ok
        if report["kernels"]:
            print("Kernel geometric mean speedup", round(report["kernel_speedup"], 5))
        sys.exit(int(failed))


if __name__ == "__main__":
    main()
