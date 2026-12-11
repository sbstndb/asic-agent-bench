"""Run a reproducible, sequential Harbor matrix on fresh VM overlays."""
import argparse
import json
import math
import os
from pathlib import Path
import subprocess
import sys
import tomllib

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("config", type=Path)
parser.add_argument("base", type=Path)
parser.add_argument("output", type=Path)
parser.add_argument("--dry-run", action="store_true")
parser.add_argument("--install-only", action="store_true",
                    help="Check each model harness once without inference or grading")
args = parser.parse_args()
with args.config.open("rb") as source:
    config = tomllib.load(source)
tasks = config["campaign"]["tasks"]
repeats = config["campaign"].get("repeats", 1)
eda_threads = config["campaign"].get("eda_threads", 2)
if type(eda_threads) is not int or eda_threads < 1:
    parser.error("eda_threads must be a positive integer")
agent_seconds = config["campaign"].get("agent_seconds")
if agent_seconds is not None and (type(agent_seconds) is not int or agent_seconds < 1):
    parser.error("agent_seconds must be a positive integer")
profiles = config["profile"]
if not tasks or len(set(tasks)) != len(tasks) or any(
    not (root / "tasks" / name / "task.toml").is_file() or "/" in name for name in tasks
):
    parser.error("campaign.tasks must list unique local task IDs")
if type(repeats) is not int or repeats < 1:
    parser.error("repeats must be a positive integer")
names = set()
for p in profiles:
    name = p["name"]
    if not name or not name.replace("-", "").isalnum() or name in names:
        parser.error("profile names must be unique alphanumeric IDs with optional hyphens")
    names.add(name)
    if p["harness"] not in {"claude-code", "codex", "pi", "opencode", "oracle"} or not p["model"]:
        parser.error("invalid harness or model")
    if p["harness"] != "oracle" and not p.get("version"):
        parser.error("each model profile must pin its harness version")
if not profiles:
    parser.error("at least one profile is required")
metrics = config.get("physical_metrics", {})
for task, spec in metrics.items():
    if task not in tasks or not spec.get("key") or spec.get("direction") not in {"min", "max"}:
        parser.error("physical metric must select a campaign task, a report key and min/max direction")
    if "reference" in spec and (
        type(spec["reference"]) not in (int, float) or not math.isfinite(spec["reference"])
    ):
        parser.error("physical metric reference must be a finite number")

run_tasks = tasks[:1] if args.install_only else tasks
run_profiles = [p for p in profiles if p["harness"] != "oracle"] if args.install_only else profiles
run_repeats = 1 if args.install_only else repeats
if not run_profiles:
    parser.error("install-only requires at least one model profile")

plan = [
    dict(task=task, profile=p["name"], harness=p["harness"], model=p["model"], repeat=i,
         physical_metric=None if args.install_only else metrics.get(task),
         install_only=args.install_only, agent_seconds=None if args.install_only else agent_seconds)
    for task in run_tasks for p in run_profiles for i in range(1, run_repeats + 1)
]
if args.dry_run:
    print(json.dumps(plan, indent=2))
    sys.exit(0)

args.base.resolve(strict=True)
grader_root = None if args.install_only else config["campaign"].get("grader_root")
if not args.install_only:
    for p in profiles:
        if "REPLACE_WITH_" in p["model"]:
            parser.error(f"{p['name']}: set an actual model ID")
        if "credentials_file" in p:
            credential_path = args.config.parent / p["credentials_file"]
            if not credential_path.is_file():
                parser.error(f"{p['name']}: credentials file is missing at {credential_path}")
    if grader_root:
        for task in tasks:
            grader = args.config.parent / grader_root / task / "test.sh"
            if not grader.is_file():
                parser.error(f"{task}: grader test.sh is missing at {grader}")
args.output.mkdir(parents=True)
(args.output / "plan.json").write_text(json.dumps(plan, indent=2) + "\n")
by_name = {p["name"]: p for p in profiles}
runner = root / "scripts" / "vm-run.sh"
runner_source = runner.read_text()
with (args.output / "runs.jsonl").open("x") as log:
    exit_code = 0
    for run in plan:
        p = by_name[run["profile"]]
        output = args.output / f'{run["task"]}--{run["profile"]}--{run["repeat"]:02}'
        env = os.environ.copy()
        env.pop("BENCH_ENV_FILE", None)
        env.pop("BENCH_GRADE_TESTS", None)
        env.pop("BENCH_HARNESS_VERSION", None)
        env["BENCH_INSTALL_ONLY"] = "1" if args.install_only else "0"
        if "eda_threads" in config["campaign"]:
            env["BENCH_EDA_THREADS"] = str(eda_threads)
        for key, var in (
            ("ram_mib", "BENCH_RAM_MIB"),
            ("vcpus", "BENCH_VCPUS"),
            ("checkpoint_seconds", "BENCH_CHECKPOINT_INTERVAL"),
            ("cpu_seconds", "BENCH_CPU_SECONDS"),
            ("agent_seconds", "BENCH_AGENT_SECONDS"),
        ):
            if key in config["campaign"]:
                env[var] = str(config["campaign"][key])
        if "version" in p:
            env["BENCH_HARNESS_VERSION"] = p["version"]
        if args.install_only:
            env.pop("BENCH_CPU_SECONDS", None)
        else:
            if "credentials_file" in p:
                env["BENCH_ENV_FILE"] = str((args.config.parent / p["credentials_file"]).resolve(strict=True))
            if grader_root:
                tests = (args.config.parent / grader_root / run["task"]).resolve(strict=True)
                env["BENCH_GRADE_TESTS"] = str(tests)
            elif run["harness"] == "oracle":
                env["BENCH_GRADE_TESTS"] = str(root / "tasks" / run["task"] / "tests")
        command = [
            "bash", "-c", runner_source, runner, args.base, run["task"],
            run["harness"], run["model"], output,
        ]
        print(f'{run["task"]} / {run["profile"]} / {run["repeat"]}', flush=True)
        status = subprocess.run(command, env=env).returncode
        captures = output / "checkpoints"
        has_checkpoint_index = (captures / "captures.tsv").is_file() or (
            captures / "proposals/observed.tsv"
        ).is_file()
        if not args.install_only and config["campaign"].get("replay_checkpoints") and has_checkpoint_index:
            tests = env.get("BENCH_GRADE_TESTS")
            if tests:
                replay = [
                    sys.executable, root / "scripts" / "replay.py", run["task"],
                    captures, output / "replay", "--tests", tests,
                ]
                metric = run["physical_metric"]
                if metric:
                    replay.extend(["--physical-metric", metric["key"]])
                replay_status = subprocess.run(replay).returncode
                if status == 0:
                    status = replay_status
        if not args.install_only and output.is_dir() and config["campaign"].get("replay_checkpoints"):
            audit = subprocess.run([sys.executable, root / "scripts" / "audit.py", output])
            if status == 0:
                status = audit.returncode
        print(json.dumps({**run, "status": status, "directory": output.name}), file=log, flush=True)
        if status != 0:
            exit_code = 1
sys.exit(exit_code)
