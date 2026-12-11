import json
from pathlib import Path

profiles = []
for line in Path("trace.log").read_text().splitlines():
    if line.startswith("profile "):
        fields = iter(line.split())
        profiles.append({key: float(value) for key, value in zip(fields, fields)})
assert len(profiles) == 4
Path("/logs/verifier/functional.json").write_text(json.dumps(profiles, indent=2) + "\n")
