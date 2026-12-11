"""Translate candidate coordinates to a trusted OpenROAD placement script."""
import json
import math
from pathlib import Path
import sys

source, output = map(Path, sys.argv[1:])
locations = json.loads(source.read_text())
if not isinstance(locations, list) or len(locations) != 4:
    raise SystemExit("placement.json must contain four [x, y] coordinates")

commands = []
for bank, coordinate in enumerate(locations):
    if not isinstance(coordinate, list) or len(coordinate) != 2 or any(
        type(value) not in (int, float) or not math.isfinite(value) for value in coordinate
    ):
        raise SystemExit(f"bank {bank}: expected two finite coordinates")
    x, y = coordinate
    if not (2 <= x <= 80 - 8.36 and 2 <= y <= 64 - 42):
        raise SystemExit(f"bank {bank}: the 8.36 × 42 µm macro must fit in the core")
    name = rf"banks\[{bank}\].ram"
    commands.append(f"place_macro -macro_name {{{name}}} -location {{{x:.6f} {y:.6f}}} -orientation R0")
output.write_text("\n".join(commands) + "\n")
