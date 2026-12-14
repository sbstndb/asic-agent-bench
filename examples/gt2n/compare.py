"""Summarize the two ORFS GCD runs, comparing pre-fill areas and like-stage timing."""
import json
from pathlib import Path
import sys

out = Path(sys.argv[1])
summary = {}
for pdk, unit, load in (("gt2n", "1pF", "0.0050"), ("asap7", "1fF", "5.0000")):
    sub = Path(pdk) / "gcd/base"
    final = out / "results" / sub
    m = json.loads((out / "reports" / sub / "metadata.json").read_text())
    if not (final / "6_final.gds").stat().st_size:
        raise ValueError(f"{pdk}: empty GDS")
    if (m["run__flow__platform__capacitance_units"] != unit
            or m["run__flow__platform__time_units"] != "1ps"
            or f"set_load -pin_load {load} " not in (final / "6_final.sdc").read_text()):
        raise ValueError(f"{pdk}: unexpected units or output load")
    summary[pdk] = {
        "rtl_sha256": (out / f"{pdk}.log").read_text().split()[0],
        "global_route_stdcell_um2": m["globalroute__design__instance__area__stdcell"],
        "global_route_setup_ps": m["globalroute__timing__setup__ws"],
        "global_route_hold_ps": m["globalroute__timing__hold__ws"],
        "wire_um": m["detailedroute__route__wirelength"],
        "router_drc": m["detailedroute__route__drc_errors"],
        "final_spef": (final / "6_final.spef").is_file(),
        "final_setup_ps": m["finish__timing__setup__ws"],
        "final_hold_ps": m["finish__timing__hold__ws"],
        "final_max_slew_violations": m["finish__timing__drv__max_slew"],
        "final_max_cap_violations": m["finish__timing__drv__max_cap"],
    }
if summary["gt2n"]["rtl_sha256"] != summary["asap7"]["rtl_sha256"]:
    raise ValueError("GCD RTL mismatch")
print(json.dumps(summary, indent=2, allow_nan=False))
