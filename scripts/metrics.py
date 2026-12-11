"""Read Harbor trial telemetry without treating its staging reward as a verdict."""
import argparse
from datetime import datetime
import json
import math
from pathlib import Path

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("trial", type=Path)
parser.add_argument("--grade", type=Path, help="Directory holding the independent reward.txt")
parser.add_argument("--checkpoints", type=Path, help="Independently graded checkpoints.jsonl")
args = parser.parse_args()
trial = json.loads((args.trial / "result.json").read_text())
agent = trial.get("agent_info") or {}
usage = trial.get("agent_result") or {}
execution = trial.get("agent_execution") or {}
started, finished = execution.get("started_at"), execution.get("finished_at")
wall = (datetime.fromisoformat(finished) - datetime.fromisoformat(started)).total_seconds() if started and finished else None
trajectory_path = args.trial / "agent" / "trajectory.json"
trajectory = json.loads(trajectory_path.read_text()) if trajectory_path.is_file() else {}
steps = trajectory.get("steps")
agent_steps = [] if steps is None else [
    s for s in steps if s["source"] == "agent" and not s.get("is_copied_context")
]
calls = [s.get("llm_call_count") for s in agent_steps]
first = None
if args.checkpoints:
    with args.checkpoints.open() as records:
        first = next((row for line in records if (row := json.loads(line))["qualified"]), None)
reward_path = args.grade / "reward.txt" if args.grade else None
final = float(reward_path.read_text().strip()) if reward_path and reward_path.is_file() else None
timing_path = args.grade / "timing.json" if args.grade else None
timing = json.loads(timing_path.read_text()) if timing_path and timing_path.is_file() else {}
# These logs describe calls to the supplied helper. A custom build command
# or missing workspace telemetry cannot be counted from this source.
flow_path = args.trial / "artifacts/workspace/logs/eda-flow.jsonl"
routes = {}
if (
    not any(path.is_symlink() for path in (flow_path, *flow_path.parents)
            if path.is_relative_to(args.trial) and path != args.trial)
    and flow_path.is_file()
    and flow_path.stat().st_size <= 4 * 1024 * 1024
):
    with flow_path.open(encoding="utf-8", errors="replace") as records:
        for record in records:
            try:
                entry = json.loads(record)
            except ValueError:
                continue
            if not isinstance(entry, dict) or entry.get("stage") != "finish":
                continue
            attempt = entry.get("attempt")
            if not isinstance(attempt, str) or len(attempt) != 32:
                continue
            if entry.get("event") == "start":
                routes.setdefault(attempt, None)
            elif attempt in routes and entry.get("event") == "end":
                seconds = entry.get("wall_seconds")
                if type(seconds) in (int, float) and 0 <= seconds < math.inf:
                    routes[attempt] = seconds
route_times = [seconds for seconds in routes.values() if seconds is not None]

data = {
    "task": trial.get("task_name"),
    "harness": agent.get("name"),
    "harness_version": agent.get("version"),
    "model": agent.get("model_info"),
    "wall_seconds": wall,
    "grader_wall_seconds": timing.get("wall_seconds"),
    "helper_route_attempts": len(routes) if routes else None,
    "helper_route_attempts_without_end": len(routes) - len(route_times) if routes else None,
    "helper_route_wall_seconds": sum(route_times) if route_times else None,
    "input_tokens": usage.get("n_input_tokens"),
    "cached_tokens": usage.get("n_cache_tokens"),
    "output_tokens": usage.get("n_output_tokens"),
    "cost_usd_reported_by_harbor": usage.get("cost_usd"),
    "agent_steps": len(agent_steps) if steps is not None else None,
    "model_requests": sum(calls) if steps is not None and all(x is not None for x in calls) else None,
    "tool_calls": sum(len(s.get("tool_calls") or []) for s in agent_steps) if steps is not None else None,
    "first_qualified_wall_seconds": first["wall_seconds"] if first else None,
    "first_qualified_cpu_seconds": first["cpu_seconds"] if first else None,
    "final_independent_reward": final,
}
print(json.dumps(data, indent=2))
