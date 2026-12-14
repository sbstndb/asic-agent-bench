"""Export only publication-safe campaign metrics to a GitHub Pages JSON file."""
import argparse
import hashlib
import math
import json
from pathlib import Path
import subprocess
import sys

from proof_progress import proof_metrics, summarize

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("campaign", type=Path)
parser.add_argument("--name", required=True)
parser.add_argument("--source")
parser.add_argument("--include-oracles", action="store_true")
args = parser.parse_args()
rows = []
metrics = Path(__file__).with_name("metrics.py")
def read_object(path):
    return json.loads(path.read_text()) if path.is_file() else {}


def fabric_metrics(path, task):
    """Publish only aggregate controller measurements, never vectors or seeds."""
    if task not in {"crossbar-4x4", "crossbar-8x8", "mesh-4x4"}:
        return {}
    result = {}
    traffic = read_object(path / "network.json")
    if traffic:
        profiles = []
        for mode in ("parallel", "rotate", "read", "write", "opposite", "transpose", "hotspot", "mixed"):
            group = [r for r in traffic if r["mode"] == mode]
            if group:
                profiles.append({
                    "mode": mode,
                    "throughput": min(r["throughput"] for r in group),
                    "p99": max(r["p99"] for r in group),
                    "maximum": max(r["maximum"] for r in group),
                    "spread": max(r["spread"] for r in group) if mode == "hotspot" else None,
                })
        result["traffic"] = profiles
    physical = read_object(path / "physical.json")
    fields = {"area_um2": "finish__design__instance__area__stdcell",
              "setup_ps": "finish__timing__setup__ws",
              "hold_ps": "finish__timing__hold__ws",
              "drc_errors": "detailedroute__route__drc_errors"}
    if all(isinstance(physical.get(k), (int, float)) and math.isfinite(physical[k])
           for k in fields.values()):
        result["physical_result"] = {key: physical[k] for key, k in fields.items()}
        if task == "crossbar-8x8":
            phy = result["physical_result"]
            corner_fields = {"setup_ps": "timing__setup__ws", "hold_ps": "timing__hold__ws",
                             "slew": "timing__drv__max_slew", "cap": "timing__drv__max_cap"}
            for corner in ("SS", "FF"):
                data = read_object(path / (corner + ".json"))
                if all(type(data.get(k)) in (int, float) and math.isfinite(data[k])
                       for k in corner_fields.values()):
                    phy[corner] = {key: data[k] for key, k in corner_fields.items()}
                    for key in ("setup_ps", "hold_ps"):
                        phy[key] = min(phy[key], phy[corner][key])
    return result


def comparison_conditions(path, replays):
    if not replays or None in replays:
        return None
    provenance = read_object(path / "provenance.json")
    environment = read_object(path / "environment.json")
    vm = provenance.get("vm") or {}
    budget = provenance.get("budget") or {}
    timing = [read_object(path / "replay" / name / "timing.json") for name in sorted(replays)]
    grader = {
        ((row.get("image") or {}).get("id"), row.get("tests_sha256")) for row in timing
    }
    source = provenance.get("sealed_input_sha256")
    image = (environment.get("image") or {}).get("id")
    if len(grader) != 1 or not all(next(iter(grader))) or not source or not image:
        return None
    if not all(key in budget for key in ("agent_seconds", "cpu_seconds", "checkpoint_seconds")):
        return None
    if not vm or not provenance.get("eda_threads") or not environment.get("harbor") or not environment.get("system"):
        return None
    settings = {
        "vm": vm,
        "budget": budget,
        "eda_threads": provenance["eda_threads"],
    }
    identity = [settings, source, image, environment["system"], environment["harbor"], next(iter(grader))]
    return {
        **settings,
        "id": hashlib.sha256(json.dumps(identity, sort_keys=True).encode()).hexdigest(),
    }


with (args.campaign / "runs.jsonl").open() as records:
    for line in records:
        run = json.loads(line)
        if run.get("install_only") or (run["harness"] == "oracle" and not args.include_oracles):
            continue
        path = args.campaign / run["directory"]
        trials = sorted(path.glob("jobs/*/*/result.json"))
        if len(trials) > 1:
            parser.error(f"{path} contains multiple Harbor trials")
        data = {}
        checkpoints = path / "replay" / "checkpoints.jsonl"
        if trials:
            metric_args = [sys.executable, metrics, trials[0].parent, "--grade", path / "grade"]
            if checkpoints.is_file():
                metric_args.extend(["--checkpoints", checkpoints])
            data = json.loads(subprocess.check_output(metric_args))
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
        replays = set()
        if checkpoints.is_file():
            with checkpoints.open() as samples:
                for sample in samples:
                    point = json.loads(sample)
                    name = point.get("grader_directory")
                    valid_name = isinstance(name, str) and Path(name).name == name and name != ".."
                    replays.add(name if valid_name else None)
                    trajectory.append({
                        "wall_seconds": point["wall_seconds"],
                        "cpu_seconds": point["cpu_seconds"],
                        "qualified": point["qualified"],
                        "quality": point.get("quality"),
                        **{k: point[k] for k in ("proved", "obligations", "verification_seconds",
                                                  "peak_rss_kib") if k in point},
                    })
        metric = run.get("physical_metric") or {}
        rows.append({
            "task": run["task"],
            "harness": run["harness"],
            "harness_version": data.get("harness_version"),
            "model": run["model"],
            "provider": (data.get("model") or {}).get("provider"),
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
            "input_tokens": data.get("input_tokens"),
            "cached_tokens": data.get("cached_tokens"),
            "output_tokens": data.get("output_tokens"),
            "first_qualified_wall_seconds": data.get("first_qualified_wall_seconds"),
            "first_qualified_cpu_seconds": data.get("first_qualified_cpu_seconds"),
            "turns": data.get("agent_steps"),
            "model_requests": data.get("model_requests"),
            "tool_calls": data.get("tool_calls"),
            "trajectory": trajectory,
            **fabric_metrics(path / "grade", run["task"]),
            **summarize(trajectory, proof_metrics(path / "grade")),
            "comparison": comparison_conditions(path, replays),
            "metric_key": metric.get("key"),
            "metric_reference": metric.get("reference"),
            "metric_label": metric.get("label") or metric.get("key") or "Verdict",
            "metric_direction": metric.get("direction", "max"),
        })
campaign = {"name": args.name, "runs": rows}
if args.source:
    campaign["source"] = args.source
print(json.dumps({"campaigns": [campaign]}, ensure_ascii=False, indent=2))
