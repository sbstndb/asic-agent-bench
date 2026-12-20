"""Build the public Ibex VM input from the pinned upstream tree."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess

here = Path(__file__).resolve().parent
expert = here.parent
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("sources", type=Path)
parser.add_argument("destination", type=Path)
args = parser.parse_args()
root = args.sources.resolve()
out = args.destination.resolve()
subprocess.run(["python3", expert / "prepare.py", "--check", root], check=True)
out.mkdir()
env = out / "environment"
public = env / "public"
public.mkdir(parents=True)
shutil.copy(here / "instruction.md", out)
shutil.copy(here / "measure", env)
data = json.loads((expert / "development.json").read_text())
assert data["revisions"]["ibex"] == json.loads((expert / "sources.json").read_text())["ibex"]
subprocess.run(["git", "-C", root / "ibex", "archive", "-o", env / "ibex.tar",
                data["revisions"]["ibex"][1]], check=True)
(public / "baseline.json").write_text(json.dumps({k:data["probes"][k] for k in ("cpu", "ibex")}))
for name in ("cpu.sv", "ibex.sv", "probe.sh"):
    shutil.copy(expert / name, public)
(env / "Dockerfile").write_text("""FROM asic-agent-bench-systemc:local
ADD ibex.tar /opt/upstream/
COPY public/ /opt/public/
ENV SOURCE_ROOT=/workspace PUBLIC_ROOT=/opt/public
WORKDIR /workspace
RUN mkdir ibex && cp -r /opt/upstream/rtl ibex/ && ln -s /opt/upstream/vendor ibex/vendor
COPY measure /workspace/measure
""")
