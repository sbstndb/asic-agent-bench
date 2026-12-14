"""Render per-source service from an independent network.json for a case page."""
import argparse
import json
from pathlib import Path

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("task", choices=["mesh-4x4", "crossbar-4x4", "crossbar-8x8"])
parser.add_argument("measurements", type=Path)
args = parser.parse_args()
mesh = args.task == "mesh-4x4"
data = json.loads(args.measurements.read_text())
profiles = ("opposite", "transpose") if mesh else ("parallel", "hotspot")
svg = ['<svg xmlns="http://www.w3.org/2000/svg" width="840" height="360" viewBox="0 0 840 360">',
       '<rect width="840" height="360" fill="#f3f7fc"/>',
       '<g font-family="system-ui,sans-serif" text-anchor="middle" fill="#102342">']
for panel, mode in enumerate(profiles):
    rows = [r for r in data if r["mode"] == mode]
    # Use one complete window. The final winner can depend on prior bank traffic.
    row = min(rows, key=lambda r: r["throughput"])
    left = 34 + 410*panel
    svg.append(f'<text x="{left+178}" y="35" font-size="21" font-weight="650">{mode.title()}</text>')
    for i, count in enumerate(row["delivered"]):
        x = left + 91*(i%4)
        y = 60 + 65*(i//4) if mesh else 215
        if args.task == "crossbar-8x8":
            y = 116 + 133*(i//4)
            height = round(count * 54 / row["cycles"], 2)
            svg.append(f'<rect x="{x}" y="{y-height}" width="80" height="{height}" fill="#14877b"/>')
        elif not mesh:
            height = round(count * 135 / row["cycles"], 2)
            svg.append(f'<rect x="{x}" y="{y-height}" width="80" height="{height}" fill="#14877b"/>')
        color = "#143b73" if count>=400 else "#1a7282" if count>=200 else "#d7e6f4"
        ink = "#fff" if count>=200 else "#102342"
        svg.extend([f'<rect x="{x}" y="{y}" width="80" height="58" fill="{color}" rx="4"/>',
                    f'<text x="{x+40}" y="{y+19}" font-size="14" fill="{ink}">{"Node " if mesh else "M"}{i}</text>',
                    f'<text x="{x+40}" y="{y+46}" font-size="22" fill="{ink}">{count}</text>'])
    unit = "flits" if mesh else "replies"
    svg.append(f'<text x="{left+178}" y="341" font-size="16">{sum(row["delivered"]):,} {unit} in {row["cycles"]:,} cycles</text>')
svg.append("</g></svg>")
Path("docs/assets/reference", args.task+".svg").write_text("\n".join(svg)+"\n")
