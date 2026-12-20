"""Re-run public measurements using only submitted RTL and a trusted pilot image."""
import argparse
from pathlib import Path
import subprocess
import shutil
import tempfile
from freeze import digest

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("image", help="Trusted image built from package.py")
parser.add_argument("workspace", type=Path)
parser.add_argument("--holdout", type=Path)
parser.add_argument("--digest")
args = parser.parse_args()
if bool(args.holdout) != bool(args.digest):
    parser.error("Pass both --holdout and --digest")
if args.holdout and digest(args.holdout) != args.digest:
    parser.error("Controller cases changed")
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
           "--env", "PYTHONDONTWRITEBYTECODE=1"]
    failed = False

    def execute(label, command, mounts=()):
        print(f"Checking {label}", flush=True)
        try:
            result = subprocess.run([*run, *mounts, "--entrypoint", command[0],
                                     args.image, *command[1:]], timeout=300)
            return result.returncode != 0
        except subprocess.TimeoutExpired:
            print(f"{label} timed out")
            return True

    for mode in ("check", "fetch", "stall", "", "programs"):
        failed |= execute(mode or "cpu", ["/workspace/measure"] + ([mode] if mode else []))
    if args.holdout:
        # Never put the controller directory, seeds or private cases in the guest image.
        with tempfile.TemporaryDirectory() as work:
            cases = Path(work)
            for path in args.holdout.iterdir():
                shutil.copyfile(path, cases / path.name).chmod(0o444)
            cases.chmod(0o755)
            if digest(cases) != args.digest:
                raise ValueError("Staged cases differ from frozen plan")
            for idx, line in enumerate((cases / "stalls").read_text().splitlines()):
                start, duration = map(int, line.split())
                failed |= execute(f"private stall {idx}", ["bash", "/opt/public/probe.sh",
                                  "ibex", f"+pause={start}", f"+duration={duration}"])
            failed |= execute("private programs", ["/workspace/measure", "programs"],
                              ["--mount", f"type=bind,source={cases},target=/programs,readonly"])
    raise SystemExit(int(failed))
