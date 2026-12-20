"""Extract pre-placement physical evidence for the public Ibex comparison."""
import argparse
import json
from pathlib import Path
import re


def collect(directory):
    base = Path("asap7/expert_ibex/base")
    reports = directory / "reports" / base
    if not (directory / "results" / base / "2_floorplan.odb").is_file():
        raise ValueError(f"{directory} has no completed floorplan")
    if "Found and reported 0 problems." not in (reports / "synth_check.txt").read_text():
        raise ValueError("Synthesis check incomplete")
    text = (reports / "synth_stat.txt").read_text()
    area = re.search(r"Chip area for module .*ibex_top': ([0-9.]+)", text)
    cells = re.search(r"^\s+(\d+) .* cells$", text, re.M)
    if not area or not cells:
        raise ValueError("Missing Ibex area or cell count")
    info = json.loads((directory / "logs" / base / "2_1_floorplan.json").read_text())
    return dict(synthesis_cells=int(cells[1]), synthesis_um2=float(area[1]),
                floorplan_um2=info["floorplan__design__instance__area__stdcell"],
                setup_ps=info["floorplan__timing__setup__ws"],
                hold_ps=info["floorplan__timing__hold__ws"])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path)
    parser.add_argument("three_requests", type=Path)
    args = parser.parse_args()
    output = dict(baseline=collect(args.baseline), three_requests=collect(args.three_requests))
    print(json.dumps(output, indent=2, allow_nan=False))
