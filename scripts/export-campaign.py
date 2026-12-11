"""Export only publication-safe campaign metrics to a GitHub Pages JSON file."""
import argparse
import json
from pathlib import Path
import subprocess
import sys

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("campaign", type=Path)
parser.add_argument("--name", required=True)
parser.add_argument("--source")
parser.add_argument("--include-oracles", action="store_true")
args = parser.parse_args()
rows = []
metrics = Path(__file__).with_name("metrics.py")
with (args.campaign / "runs.jsonl").open() as records:
    for line in records:
        run = json.loads(line)
        if run["harness"] == "oracle" and not args.include_oracles:
            continue
        path = args.campaign / run["directory"]
        trials = sorted(path.glob("jobs/*/*/result.json"))
        if len(trials) > 1:
            parser.error(f"{path} contains multiple Harbor trials")
        data = {}
        if trials:
            result = subprocess.check_output(
                [sys.executable, metrics, trials[0].parent, "--grade", path / "grade"]
            )
            data = json.loads(result)
        vm = json.loads((path / "run.json").read_text()) if (path / "run.json").is_file() else {}
        status_path = path / "trial-status.json"
        execution = json.loads(status_path.read_text())["execution"] if status_path.is_file() else None
        reward = data.get("final_independent_reward")
        verdict = (
            "Valid" if reward == 1
            else "Grader failed" if reward is not None
            else "CPU budget reached" if execution is None and run["status"] == 124
            else "Interrupted" if execution is None and run["status"] else "Not graded"
        )
        trajectory = []
        checkpoints = path / "replay" / "checkpoints.jsonl"
        if checkpoints.is_file():
            with checkpoints.open() as samples:
                for sample in samples:
                    point = json.loads(sample)
                    trajectory.append({
                        "wall_seconds": point["wall_seconds"],
                        "cpu_seconds": point["cpu_seconds"],
                        "qualified": point["qualified"],
                        "quality": point.get("quality"),
                    })
        metric = run.get("physical_metric") or {}
        rows.append({
            "task": run["task"],
            "harness": run["harness"],
            "model": run["model"],
            "repeat": run["repeat"],
            "verdict": verdict,
            "execution": execution,
            "wall_seconds": data.get("wall_seconds"),
            "grader_wall_seconds": data.get("grader_wall_seconds"),
            "helper_route_attempts": data.get("helper_route_attempts"),
            "helper_route_attempts_without_end": data.get("helper_route_attempts_without_end"),
            "helper_route_wall_seconds": data.get("helper_route_wall_seconds"),
            "cpu_seconds": vm.get("qemu_cpu_seconds"),
            "cost_usd": data.get("cost_usd_reported_by_harbor"),
            "turns": data.get("agent_steps"),
            "model_requests": data.get("model_requests"),
            "tool_calls": data.get("tool_calls"),
            "trajectory": trajectory,
            "metric_label": metric.get("label") or metric.get("key") or "Verdict",
            "metric_direction": metric.get("direction", "max"),
        })
campaign = {"name": args.name, "runs": rows}
if args.source:
    campaign["source"] = args.source
print(json.dumps({"campaigns": [campaign]}, ensure_ascii=False, indent=2))
