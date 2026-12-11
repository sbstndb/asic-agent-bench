"""Verify the effective clock definitions and the actual timed data paths."""
import json
import math
from pathlib import Path
import re
import sys

work = Path(sys.argv[1])
sdc = (work / "effective.sdc").read_text().replace("{", "").replace("}", "")
primary = r"^create_clock -name core -period (\d+(?:\.\d+)?) \[get_ports core_clk\]$"
match = re.search(primary, sdc, re.M)
if not match or float(match[1]) != 10 or len(re.findall(r"^create_clock\b", sdc, re.M)) != 1:
    raise SystemExit("expected one 10 ns primary clock on core_clk")
generated = [line for line in sdc.splitlines() if line.startswith("create_generated_clock ")]
required = ("-name divided", "-source [get_ports core_clk]", "-divide_by 2", "[get_pins divider/Q]")
if len(generated) != 1 or any(term not in generated[0] for term in required):
    raise SystemExit("expected a divide-by-two generated clock at divider/Q")
if not re.search(r"^set_input_delay 2(?:\.0+)? .*\[get_clocks core\].*\[get_ports data_in\]", sdc, re.M):
    raise SystemExit("preserve the input delay")
if not re.search(r"^set_output_delay 3(?:\.0+)? .*\[get_clocks divided\].*\[get_ports data_out\]", sdc, re.M):
    raise SystemExit("preserve the output delay")

metrics = {}
for report in ("setup", "hold"):
    checks = json.loads((work / f"{report}.json").read_text())["checks"]
    path = next((p for p in checks if (p.get("startpoint"), p.get("endpoint")) ==
                 ("launch_ff/Q", "capture_ff/D")), None)
    if not path or (path["source_clock"], path["target_clock"]) != ("core", "divided"):
        raise SystemExit(f"{report}: required clock crossing is missing")
    if not math.isfinite(path["slack"]) or path["slack"] < 0:
        raise SystemExit(f"{report}: timing violation")
    metrics[f"{report}_slack_ns"] = path["slack"] * 1e9
Path("/logs/verifier/physical.json").write_text(json.dumps(metrics, indent=2) + "\n")
