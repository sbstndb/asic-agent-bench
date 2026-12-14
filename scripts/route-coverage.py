"""Measure the union of the displayed metal polygons inside each die."""
import json
import sys
import klayout.db as db


def coverage(layout):
    die = db.Box(*(round(v/layout["database_unit_um"]) for v in layout["die_um"]))
    result = {}
    for layer, polygons in layout["layers"].items():
        metal = db.Region()
        for p in polygons:
            if len(p) == 4:
                metal.insert(db.Box(*p))
            else:
                metal.insert(db.Polygon([db.Point(x, y) for x, y in zip(p[::2], p[1::2])]))
        result[layer] = round(100 * (metal & db.Region(die)).merged().area() / die.area(), 4)
    return result


for line in sys.stdin:
    print(json.dumps(coverage(json.loads(line))), flush=True)
