"""Read Harbor trial telemetry without treating its staging reward as a verdict."""
import argparse
from datetime import datetime
import json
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
data = {
    "task": trial.get("task_name"),
    "harness": agent.get("name"),
    "harness_version": agent.get("version"),
    "model": agent.get("model_info"),
    "wall_seconds": wall,
    "grader_wall_seconds": timing.get("wall_seconds"),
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
