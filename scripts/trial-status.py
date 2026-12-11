"""Record Harbor trial completion independently of the process exit code."""
import argparse
import json
from pathlib import Path

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("run", type=Path)
parser.add_argument("harness")
parser.add_argument("--version")
parser.add_argument("--install-only", action="store_true")
args = parser.parse_args()
trials = list(args.run.glob("jobs/*/*/result.json"))
result = {"execution": "Incomplete"}
if (args.run / "cpu-budget-reached").is_file():
    result["execution"] = "CPU budget reached"
elif len(trials) == 1:
    trial = json.loads(trials[0].read_text())
    agent = trial.get("agent_info") or {}
    setup = trial.get("agent_setup") or {}
    execution = trial.get("agent_execution")
    exception = trial.get("exception_info")
    if exception:
        result.update(
            execution="Trial failed" if execution else "Setup failed",
            exception_type=exception.get("exception_type"),
        )
    elif (
        agent.get("name") == args.harness
        and (not args.version or agent.get("version") == args.version)
        and setup.get("finished_at")
    ):
        if args.install_only and execution is None:
            result["execution"] = "Installed"
        elif not args.install_only and execution and execution.get("finished_at"):
            result["execution"] = "Completed"
(args.run / "trial-status.json").write_text(json.dumps(result, indent=2) + "\n")

if result["execution"] not in {"Completed", "Installed"}:
    raise SystemExit(f"{args.harness}: {result['execution']}")
if args.install_only:
    print(f"Installed {args.harness} {agent.get('version')} in the disposable VM")
