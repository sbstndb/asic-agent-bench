"""Run a reproducible, sequential Harbor matrix on fresh VM overlays."""
import argparse
import fcntl
import hashlib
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
parser.add_argument("--limit", type=int, help="Maximum new trials in this invocation")
parser.add_argument("--resume", action="store_true", help="Continue a matching campaign")
parser.add_argument("--retry-interrupted", action="store_true",
                    help="Keep incomplete attempts and launch a fresh attempt for each")
args = parser.parse_args()
if args.limit is not None and args.limit < 1:
    parser.error("--limit must be positive")
if args.retry_interrupted and not args.resume:
    parser.error("--retry-interrupted requires --resume")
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
resources = config.get("task_resources", {})
if not isinstance(resources, dict):
    parser.error("task_resources must be a table")
for task, spec in resources.items():
    if task not in tasks or not isinstance(spec, dict) or set(spec) - {"ram_mib", "checkpoint_seconds"}:
        parser.error("task_resources must select a campaign task and supported resource fields")
    if any(type(n) is not int or n <= 0 for n in spec.values()):
        parser.error("task_resources values must be positive integers")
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
def trial_name(run):
    return f'{run["task"]}--{run["profile"]}--{run["repeat"]:02}'


def fingerprint():
    base = args.base.resolve()
    stat = base.stat()
    digest = hashlib.sha256(args.config.read_bytes())
    inputs = [root / "scripts"]
    for task in run_tasks:
        inputs.extend([root / "tasks" / task, root / "docs/tasks" / f"{task}.html"])
        if grader_root:
            inputs.append(args.config.parent / grader_root / task)
    for source in inputs:
        paths = sorted(source.rglob("*")) if source.is_dir() else [source]
        for path in paths:
            if path.is_file() and "__pycache__" not in path.parts:
                digest.update(str(path.resolve()).encode() + b"\0")
                digest.update(hashlib.sha256(path.read_bytes()).digest())
    return dict(inputs=digest.hexdigest(), base=str(base), size=stat.st_size,
                modified_ns=stat.st_mtime_ns, install_only=args.install_only,
                settings={k: v for k, v in os.environ.items()
                          if k in {"BENCH_ACCEL", "BENCH_CPU_MODEL", "BENCH_CPU_SECONDS",
                                   "BENCH_RAM_MIB", "BENCH_VCPUS", "BENCH_AGENT_SECONDS",
                                   "BENCH_CHECKPOINT_INTERVAL", "BENCH_EDA_THREADS"}})


if args.resume and not args.output.is_dir():
    parser.error("campaign directory missing")
if not args.resume:
    if args.output.exists():
        parser.error("output already exists, use --resume or a new directory")
    args.output.mkdir(parents=True, mode=0o700)
lock = (args.output / ".lock").open("a")
try:
    fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
except BlockingIOError:
    parser.error("another runner owns this campaign")
manifest = args.output / "inputs.json"
plan_file = args.output / "plan.json"
ledger = args.output / "runs.jsonl"
completed = {}
if args.resume:
    if not all(path.is_file() for path in (manifest, plan_file, ledger)):
        parser.error("resume requires a campaign with inputs.json, plan.json and runs.jsonl")
    if json.loads(manifest.read_text()) != fingerprint() or json.loads(plan_file.read_text()) != plan:
        parser.error("campaign inputs changed, use a new output directory")
    expected = {trial_name(run): run for run in plan}
    records = ledger.read_text()
    if records and not records.endswith("\n"):
        parser.error("incomplete final ledger line, inspect runs.jsonl before resuming")
    for line in records.splitlines():
        record = json.loads(line)
        name = trial_name(record)
        if (name in completed or name not in expected or type(record.get("status")) is not int
                or any(record.get(k) != v for k, v in expected[name].items())):
            parser.error("invalid campaign ledger")
        completed[name] = record
else:
    manifest.write_text(json.dumps(fingerprint(), indent=2) + "\n")
    plan_file.write_text(json.dumps(plan, indent=2) + "\n")
    ledger.touch(exist_ok=False)
by_name = {p["name"]: p for p in profiles}
runner = root / "scripts" / "vm-run.sh"
runner_source = runner.read_text()
pending = [run for run in plan if trial_name(run) not in completed]
print(f"{len(completed)} recorded, {len(pending)} pending", flush=True)
with ledger.open("a") as log:
    exit_code = int(any(row["status"] != 0 for row in completed.values()))
    for run in pending[:args.limit]:
        p = by_name[run["profile"]]
        name = trial_name(run)
        output = args.output / name
        attempt = 1
        while output.exists() or (args.output / f".{output.name}.started").exists():
            if not args.retry_interrupted:
                parser.error(f"{output} has no final record. Inspect it before using --retry-interrupted")
            attempt += 1
            output = args.output / f"{name}--attempt-{attempt}"
        marker = args.output / f".{output.name}.started"
        marker.touch(exist_ok=False)
        env = os.environ.copy()
        env.pop("BENCH_ENV_FILE", None)
        env.pop("BENCH_GRADE_TESTS", None)
        env.pop("BENCH_HARNESS_VERSION", None)
        env["BENCH_INSTALL_ONLY"] = "1" if args.install_only else "0"
        if "eda_threads" in config["campaign"]:
            env["BENCH_EDA_THREADS"] = str(eda_threads)
        settings = config["campaign"] | resources.get(run["task"], {})
        for key, var in (
            ("ram_mib", "BENCH_RAM_MIB"),
            ("vcpus", "BENCH_VCPUS"),
            ("checkpoint_seconds", "BENCH_CHECKPOINT_INTERVAL"),
            ("cpu_seconds", "BENCH_CPU_SECONDS"),
            ("agent_seconds", "BENCH_AGENT_SECONDS"),
        ):
            if key in settings:
                env[var] = str(settings[key])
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
        os.fsync(log.fileno())
        marker.unlink()
        if status != 0:
            exit_code = 1
sys.exit(exit_code)
