"""Build the public Ibex VM input from the pinned upstream tree."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

here = Path(__file__).resolve().parent
expert = here.parent
sys.path.insert(0, str(expert / "programs"))
from generate import generate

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
suite = env / "suite"
suite.mkdir()
for name in ("run.sh", "system.sv", "compare.py"):
    shutil.copy(expert / "programs" / name, suite)
for name in ("programs.py", "check.py"):
    shutil.copy(here / name, suite)
programs = env / "programs"
programs.mkdir()
with tempfile.TemporaryDirectory() as work:
    compiled = Path(work) / "compiled"
    subprocess.run([sys.executable, expert / "programs/build.py", root, compiled], check=True)
    if (compiled / "sha256.json").read_bytes() != (expert / "programs/sha256.json").read_bytes():
        sys.exit("Compiler changed upstream binary hashes. Reproduce the pinned toolchain.")
    for image in compiled.glob("*.hex"):
        shutil.copy(image, programs)
generate(programs, 42, 4)
shutil.copy(expert / "programs/reference.log.txt", programs / "reference.log")
physical = env / "physical"
physical.mkdir()
for name in ("config.mk", "constraint.sdc", "floorplan.json"):
    shutil.copy(expert / "physical" / name, physical)
shutil.copy(here / "physical", public)
(env / "Dockerfile").write_text("""FROM asic-agent-bench-physical:local
COPY --from=asic-agent-bench-systemc:local /usr/bin/verilator /usr/bin/verilator_bin /usr/bin/
COPY --from=asic-agent-bench-systemc:local /usr/share/verilator/ /usr/share/verilator/
COPY suite/ /suite/
COPY programs/ /programs/
COPY physical/ /bench/physical/
RUN ln -s /workspace /sources
ADD ibex.tar /opt/upstream/
COPY public/ /opt/public/
ENV SOURCE_ROOT=/workspace PUBLIC_ROOT=/opt/public
WORKDIR /workspace
RUN mkdir ibex && cp -r /opt/upstream/rtl ibex/ && ln -s /opt/upstream/vendor ibex/vendor
COPY measure /workspace/measure
""")
