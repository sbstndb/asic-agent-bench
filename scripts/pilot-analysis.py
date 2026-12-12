"""Enrich an audited Codex campaign export with observed coverage and usage."""
import argparse
import collections
from datetime import datetime
from decimal import Decimal
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time
import tomllib
import urllib.parse
import urllib.request

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("root", type=Path)
parser.add_argument("--name", required=True)
parser.add_argument("--receipts", type=Path, help="Local provider-generation cost cache")
parser.add_argument("--fetch-costs", action="store_true", help="Look up observed OpenRouter generation receipts")
parser.add_argument("--inkling-pilot", action="store_true", help="Check the published pilot configuration and select its Pages layout")
args = parser.parse_args()
if args.fetch_costs and (not args.receipts or not os.getenv("OPENROUTER_API_KEY")):
    parser.error("Provide --receipts and OPENROUTER_API_KEY")
root = args.root
scripts = Path(__file__).resolve().parent
ledger = (root/"runs.jsonl").read_text()
records = [json.loads(l) for l in ledger.splitlines()]
if any(r["harness"] != "codex" or r.get("install_only") for r in records):
    parser.error("Expected a Codex inference campaign")
export = json.loads(subprocess.check_output([sys.executable, scripts/"export-campaign.py", root,
                                            "--name", args.name]))
if ledger != (root/"runs.jsonl").read_text():
    parser.error("Campaign changed during export. Retry with a stable ledger.")
campaign = export["campaigns"][0]
if args.inkling_pilot:
    config = tomllib.loads((scripts.parent / "configs/inkling-pilot.example.toml").read_text())
    settings, profile = config["campaign"], config["profile"][0]
    runs = campaign["runs"]
    if [r["task"] for r in runs] != settings["tasks"]:
        parser.error("Expected one run per pilot task in configuration order")
    for run in runs:
        vm = run["comparison"]["vm"]
        if (run["model"] != profile["model"] or run["harness_version"] != profile["version"]
                or any(int(vm[k]) != settings[k] for k in ("vcpus", "ram_mib"))
                or run["repeat"] != 1 or run["wall_seconds"] is None):
            parser.error("Pilot settings differ or agent duration missing")
    campaign["kind"] = "inkling-pilot-v1"
costs = json.loads(args.receipts.read_text()) if args.receipts and args.receipts.exists() else {}


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


def receipt(generation, model):
    if generation not in costs and args.fetch_costs and model.startswith("openrouter/"):
        time.sleep(1.1)
        query = urllib.parse.urlencode({"id":generation})
        request = urllib.request.Request("https://openrouter.ai/api/v1/generation?" + query,
            headers={"Authorization":"Bearer " + os.environ["OPENROUTER_API_KEY"]})
        try:
            with urllib.request.build_opener(NoRedirect).open(request, timeout=12) as result:
                data = json.load(result, parse_float=Decimal)["data"]
            if data.get("id") != generation or not re.fullmatch(re.escape(model.split("/",1)[1]) + r"(-[0-9]{8})?", data.get("model") or ""):
                return None
            value = Decimal(str(data["total_cost"]))
            if not value.is_finite() or value < 0:
                return None
            costs[generation] = str(value)
            tmp = args.receipts.with_suffix(".partial")
            tmp.write_text(json.dumps(costs))
            tmp.replace(args.receipts)
        except (OSError, KeyError, ValueError, ArithmeticError):
            return None
    return Decimal(costs[generation]) if generation in costs else None


for row, run in zip(records, campaign["runs"], strict=True):
    directory = root / row["directory"]
    run["wall_seconds_including_export"] = json.loads((directory / "run.json").read_text())["wall_seconds_including_export"]
    agents = list(directory.glob("jobs/*/*/agent"))
    run["checkpoint_count"] = len(run["trajectory"])
    run["valid_checkpoints"] = sum(p["qualified"] for p in run["trajectory"])
    valid = [p["qualified"] for p in run["trajectory"]]
    if run["verdict"] in ("Valid", "Grader failed"):
        valid.append(run["verdict"] == "Valid")
    run["observed_regressions"] = sum(a and not b for a,b in zip(valid,valid[1:]))
    if len(agents) != 1:
        continue
    agent = agents[0]
    generations = {}
    logged = {}
    for path in agent.glob("sessions/**/*.jsonl"):
        for line in path.read_text().splitlines():
            item = json.loads(line)
            if item.get("type") != "token_usage_record":
                continue
            payload = item["payload"]
            ident = payload.get("response_id")
            if ident and re.fullmatch(r"gen-[0-9]+-[A-Za-z0-9]+", ident):
                generations[ident] = payload
                if item.get("timestamp"):
                    logged[ident] = datetime.fromisoformat(item["timestamp"]).timestamp()
    if generations:
        run["native_turns"] = len({v["turn_id"] for v in generations.values() if v.get("turn_id")})
        run["provider_requests"] = len(generations)
        receipts = [receipt(g, run["model"]) for g in generations]
        run["cost_coverage"] = sum(c is not None for c in receipts)
        clock = directory / "checkpoints/started_ns"
        if clock.exists() and len(logged) == len(generations):
            origin = int(clock.read_text()) / 1e9
            for point in run["trajectory"]:
                cutoff = origin + point["wall_seconds"]
                seen = [c for g, c in zip(generations, receipts) if logged[g] <= cutoff]
                point["logged_requests"] = len(seen)
                if all(c is not None for c in seen):
                    point["logged_cost_usd"] = float(sum(seen))
        if all(c is not None for c in receipts):
            run["cost_usd"] = float(sum(receipts))
            run["cost_source"] = "OpenRouter generation receipts"
    trajectory = agent / "trajectory.json"
    if not trajectory.exists():
        continue
    counts = collections.Counter()
    unsuccessful = 0
    for step in json.loads(trajectory.read_text())["steps"]:
        if step["source"] != "agent" or step.get("is_copied_context"):
            continue
        for call in step.get("tool_calls") or []:
            if call["function_name"] != "exec_command":
                continue
            cmd = call.get("arguments",{}).get("cmd","")
            # Command-line mentions are only an estimate of actual tool executions.
            for tool in set(re.findall(r"(?:^|[\s;/|&])(iverilog|vvp|yosys|verilator|g\+\+|make|openroad|lean)(?=\s|$)",cmd)):
                counts[tool]+=1
        for result in (step.get("observation") or {}).get("results") or []:
            if re.search(r"^Process exited with code [1-9]\d*$",str(result.get("content","")),re.M):
                unsuccessful += 1
    run["tool_mentions"] = counts
    run["nonzero_shell_results"] = unsuccessful
print(json.dumps(export,indent=2,ensure_ascii=False,allow_nan=False))
