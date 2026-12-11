"""Run a GCD flow candidate with the fixed ASAP7 design and constraints."""
import argparse
import json
import os
from pathlib import Path
import subprocess

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("candidate", type=Path)
parser.add_argument("output", type=Path)
parser.add_argument("stage", choices=("synth", "place", "finish"))
args = parser.parse_args()
params = json.loads(args.candidate.read_text())
rules = {
    "abc_area": (0, 1, (int,)),
    "core_utilization": (40, 75, (int,)),
    "place_density": (0.25, 0.75, (int, float)),
    "setup_margin": (0, 30, (int, float)),
}
if set(params) != set(rules):
    parser.error("unexpected or missing candidate fields")
for name, (minimum, maximum, types) in rules.items():
    value = params[name]
    if type(value) not in types or not minimum <= value <= maximum:
        parser.error(f"invalid value for {name}")
flow = Path(os.environ["ORFS_FLOW"])
args.output.mkdir(parents=True, exist_ok=False)
# Separate make calls finalize all stage logs before collecting metrics.
command = [
    "make", "-C", str(flow),
    f"DESIGN_CONFIG={flow / 'designs/asap7/gcd/config.mk'}",
    f"WORK_HOME={args.output.resolve()}",
    f"NUM_CORES={os.environ.get('BENCH_EDA_THREADS', '2')}", "SYNTH_USE_SYN=0",
    f"ABC_AREA={params['abc_area']}",
    f"CORE_UTILIZATION={params['core_utilization']}",
    f"PLACE_DENSITY={params['place_density']}",
    f"SETUP_SLACK_MARGIN={params['setup_margin']}",
]
subprocess.run(command + [args.stage], check=True)
subprocess.run(command + ["metadata-generate"], check=True)
