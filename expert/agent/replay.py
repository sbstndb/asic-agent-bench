"""Re-run public measurements using only submitted RTL and a trusted pilot image."""
import argparse
from pathlib import Path
import subprocess

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("image", help="Trusted image built from package.py")
parser.add_argument("workspace", type=Path)
args = parser.parse_args()
root = args.workspace.resolve(strict=True)
rtl = root / "ibex/rtl"
if rtl.resolve(strict=True) != rtl or any(p.is_symlink() for p in rtl.rglob("*")):
    raise SystemExit("Expected a plain RTL directory")
run = ["docker", "run", "--rm", "--network=none", "--memory=2g", "--cpus=2",
       "--pids-limit=256", "--cap-drop=ALL", "--security-opt=no-new-privileges",
       "--read-only", "--tmpfs", "/tmp:rw,exec,nosuid,size=768m",
       "--mount", f"type=bind,source={rtl},target=/workspace/ibex/rtl,readonly",
       "--entrypoint", "/workspace/measure", args.image]
failed = False
for options in (["fetch"], []):
    result = subprocess.run(run + options, timeout=300)
    failed |= result.returncode != 0
raise SystemExit(int(failed))
