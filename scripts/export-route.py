"""Read top-level routing polygons from an ORFS GDS using KLayout's database API."""
import argparse
import json
from pathlib import Path
import re
import xml.etree.ElementTree as ET

import klayout.db as db

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("gds", type=Path)
parser.add_argument("def_file", type=Path)
parser.add_argument("layer_properties", type=Path)
parser.add_argument("top")
args = parser.parse_args()
layout = db.Layout()
layout.read(str(args.gds))
cell = layout.cell(args.top)
if cell is None:
    parser.error(f"cell {args.top!r} missing from the GDS")

layer_map = {}
for item in ET.parse(args.layer_properties).iter("properties"):
    name = item.findtext("name", "")
    match = re.search(r"\b(M[2-7]) drawing\b", name, re.I)
    source = re.match(r"(\d+)/(\d+)@", item.findtext("source", ""))
    if match and source:
        layer_map[match[1].upper()] = tuple(map(int, source.groups()))

layer_map = dict(sorted(layer_map.items()))
geometry = {}
for name, pair in layer_map.items():
    layer = layout.find_layer(*pair)
    if layer is None:
        continue
    polygons = []
    for shape in cell.shapes(layer).each():
        if shape.is_box() or shape.is_polygon() or shape.is_path():
            polygon = shape.polygon
            polygons.append([(p.x, p.y) for p in polygon.each_point_hull()])
    if polygons:
        geometry[name] = polygons
if not geometry:
    parser.error("no top-level routing shapes found on layers M2–M7")

units, die = None, []
with args.def_file.open() as def_file:
    for line in def_file:
        if line.startswith("UNITS DISTANCE MICRONS"):
            units = int(line.split()[3])
        if line.startswith("DIEAREA"):
            die = [int(value) for value in re.findall(r"-?\d+", line)]
            break
if units is None or len(die) != 4:
    parser.error("expected a rectangular die in the DEF")

print(json.dumps({
    "top": args.top,
    "database_unit_um": layout.dbu,
    "die_um": [value / units for value in die],
    "layers": geometry,
}, separators=(",", ":")))
