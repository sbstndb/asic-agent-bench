"""Re-run public measurements using only submitted RTL and a trusted pilot image."""
import argparse
from pathlib import Path
import subprocess
import shutil
import tempfile

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("image", help="Trusted image built from package.py")
parser.add_argument("workspace", type=Path)
args = parser.parse_args()
root = args.workspace.resolve(strict=True)
rtl = root / "ibex/rtl"
if rtl.resolve(strict=True) != rtl or any(p.is_symlink() for p in rtl.rglob("*")):
    raise SystemExit("Expected a plain RTL directory")
if any(not p.is_file() for p in rtl.iterdir()):
    raise SystemExit("Expected regular RTL files")
# Captured directories are private to the controller (0700). Stage a
# read-only snapshot so a capability-free container can traverse it.
with tempfile.TemporaryDirectory() as temp:
    snapshot = Path(temp)
    for source in rtl.iterdir():
        shutil.copyfile(source, snapshot / source.name).chmod(0o444)
    snapshot.chmod(0o755)
    run = ["docker", "run", "--rm", "--network=none", "--memory=2g", "--cpus=2",
           "--pids-limit=256", "--cap-drop=ALL", "--security-opt=no-new-privileges",
           "--read-only", "--tmpfs", "/tmp:rw,exec,nosuid,size=768m",
           "--mount", f"type=bind,source={snapshot},target=/workspace/ibex/rtl,readonly",
           "--entrypoint", "/workspace/measure", args.image]
    failed = False
    for options in (["fetch"], []):
        result = subprocess.run(run + options, timeout=300)
        failed |= result.returncode != 0
    raise SystemExit(int(failed))
