import json
from pathlib import Path
import sys

data = json.loads(Path(sys.argv[1]).read_text())
print(json.dumps({
    "area_mm2": data["area_um2"] / 1000,
    "slack_ns": data["slack_ps"],
    "wirelength_mm": data["wirelength_um"] / 1000,
}))
