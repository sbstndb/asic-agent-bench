"""Require a clean implementation and two independent extracted STA reports."""
import json
import math
from pathlib import Path
import sys


def qualify(path):
    physical = json.loads(path.read_text())
    failures = []

    def check(label, value, predicate):
        if type(value) not in (int, float) or not math.isfinite(value) or not predicate(value):
            failures.append(f"{label}={value!r}")

    def timing(label, data, prefix):
        for mode in ("setup", "hold"):
            key = f"timing__{mode}__ws"
            check(f"{label} {key}", data.get(prefix + key), lambda x: 0 <= x < 1000)
        for key in ("setup__tns", "hold__tns", "drv__max_slew", "drv__max_cap",
                    "drv__setup_violation_count", "drv__hold_violation_count"):
            check(f"{label} {key}", data.get(prefix + "timing__" + key), lambda x: x == 0)

    check("DRC", physical.get("detailedroute__route__drc_errors"), lambda x: x == 0)
    timing("finish", physical, "finish__")
    for corner in ("SS", "FF"):
        data = json.loads(path.with_name(corner + ".json").read_text())
        check(corner + " coverage", data.get("coverage"), lambda x: x == 1)
        check(corner + " errors", data.get("flow__errors__count"), lambda x: x == 0)
        timing(corner, data, "")
    return failures


if __name__ == "__main__":
    errors = qualify(Path(sys.argv[1]))
    if errors:
        raise SystemExit("\n".join(errors))
