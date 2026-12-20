"""Export only the pinned public PULP project and its development environment."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import sys

here = Path(__file__).resolve().parent
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("sources", type=Path)
parser.add_argument("destination", type=Path)
args = parser.parse_args()
subprocess.run([sys.executable, here.parent / "prepare.py", "--check", args.sources], check=True)
out = args.destination
out.mkdir()
env = out / "environment"
bench = env / "bench"
bench.mkdir(parents=True)
pins = json.loads((here.parent / "sources.json").read_text())
for name in ("axi", "common_cells", "tech_cells_generic"):
    subprocess.run(["git", "-C", args.sources / name, "archive", "-o",
                    (env / f"{name}.tar").resolve(), pins[name][1]], check=True)
for path in ("axi.sv", "mixed.svh"):
    shutil.copy(here.parent / path, bench)
for path in ("compile", "stream.svh", "public.json"):
    shutil.copy(here / path, bench)
shutil.copy(here / "measure", env)
shutil.copy(here / "instruction.md", out)
(env / "Dockerfile").write_text("""FROM asic-agent-bench-systemc:local
ADD axi.tar /opt/axi/
ADD common_cells.tar /opt/common_cells/
ADD tech_cells_generic.tar /opt/tech_cells_generic/
COPY bench/ /bench/
WORKDIR /workspace
RUN mkdir axi && cp -r /opt/axi/src axi/ && ln -s /opt/axi/include axi/include && ln -s /opt/common_cells common_cells && ln -s /opt/tech_cells_generic tech_cells_generic
COPY measure /workspace/measure
""")
