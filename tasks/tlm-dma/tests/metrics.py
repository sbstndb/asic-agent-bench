import json
from pathlib import Path
import re

line = next(s for s in Path("trace.log").read_text().splitlines() if s.startswith("words "))
fields = iter(line.split())
metrics = {key: float(value) for key, value in zip(fields, fields)}
metrics["generic_cells"] = int(re.findall(r"Number of cells:\s+(\d+)", Path("area.log").read_text())[-1])
Path("/logs/verifier/functional.json").write_text(json.dumps(metrics, indent=2) + "\n")
