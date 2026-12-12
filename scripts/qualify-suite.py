"""Run isolated offline positive and negative controls serially. Never call a model."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import sys
import time
import tomllib

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("output", type=Path)
parser.add_argument("tasks", nargs="*")
parser.add_argument("--control", choices=["reference", "starter", "mutant"], default="reference")
parser.add_argument("--grader-root", type=Path, help="Local grader packs indexed by task name")
args = parser.parse_args()
out = args.output.resolve()
out.mkdir(parents=True, exist_ok=True)
tasks = {p.parent.name: p.parent for p in (root/"tasks").glob("*/task.toml")}
failed = []
for name in args.tasks or sorted(tasks):
    task = tasks[name]
    tests = (args.grader_root.resolve()/name if args.grader_root else task/"tests")
    if not (tests/"test.sh").is_file():
        sys.exit(f"Missing test pack: {name}")
    dest = out / name / args.control
    dest.mkdir(parents=True, exist_ok=False)
    if min(shutil.disk_usage(out).free, shutil.disk_usage(root).free) < 10*1024**3:
        sys.exit("Storage reserve reached")
    print(name, args.control, flush=True)
    env = task/"environment"
    image = (env/"Dockerfile").read_text().split()[1]
    command = 'mkdir -p /workspace; cp -a /seed/. /workspace/; cd /workspace; '
    if args.control != "starter":
        command += 'bash /solution/solve.sh; '
    if args.control == "mutant":
        changes = json.loads((root/"scripts/control-mutations.json").read_text())[name]
        command += """python3 - <<'PYTHON'
from pathlib import Path
path, before, after = %r
p = Path(path)
s = p.read_text()
assert before in s
p.write_text(s.replace(before, after, 1))
PYTHON
""" % changes
    timeout = tomllib.loads((task/"task.toml").read_text())["verifier"]["timeout_sec"]
    command += f'echo CONTROL_READY; exec timeout -k 15 {timeout} bash /tests/test.sh'
    started = time.monotonic()
    with (dest/"grader.log").open("w") as log:
        proc = subprocess.run(["docker","run","--rm","--network","none","--cpus","2",
            "--memory","8g" if "physical" in image else "2g","--pids-limit","512",
            "--entrypoint","bash","-v",f"{env}/workspace:/seed:ro",
            "-v",f"{tests}:/tests:ro","-v",f"{task}/solution:/solution:ro",
            "-v",f"{dest}:/logs/verifier",image,"-ec",command],
            stdout=log, stderr=subprocess.STDOUT)
    reward = dest/"reward.txt"
    score = reward.read_text().strip() if reward.exists() else None
    ready = 'CONTROL_READY' in (dest/"grader.log").read_text(errors='replace')
    passed = ready and ((score=="1" and proc.returncode==0) if args.control=="reference"
                        else (score=="0" and proc.returncode not in (0,124,125,126,127,137)))
    row = dict(task=name, control=args.control, reward=score, exit_code=proc.returncode,
               seconds=round(time.monotonic()-started,2), ok=passed,
               image=subprocess.check_output(["docker","image","inspect","--format","{{.Id}}",image],text=True).strip())
    (dest/"control.json").write_text(json.dumps(row,indent=2)+"\n")
    print("OK" if passed else "FAIL",row["seconds"],flush=True)
    if not passed:
        failed.append(name)
if failed:
    sys.exit("Failed controls: "+", ".join(failed))
