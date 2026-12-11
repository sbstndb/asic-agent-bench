"""Rasterize selected real GDS routing layers with a physical scale and legend."""
import argparse
import json
import math
from pathlib import Path
import sys

from PIL import Image, ImageDraw, ImageFont

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("output", type=Path)
parser.add_argument("--title", required=True)
parser.add_argument("--font", default="/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf")
args = parser.parse_args()
source = json.load(sys.stdin)
left, bottom, right, top = source["die_um"]
dbu = source["database_unit_um"]
width, height = right - left, top - bottom
scale = min(977 / width, 715 / height)
view_width, view_height = round(width * scale), round(height * scale)
palette = {
    "M2": "#4c8db0", "M3": "#ec9963", "M4": "#51c6a9",
    "M5": "#ae9df1", "M6": "#da80bb", "M7": "#f0d484",
}
background, panel, ink, muted = "#f4f7f8", "#0c1724", "#13263c", "#405c72"
image = Image.new("RGB", (view_width + 310, view_height + 158), background)
draw = ImageDraw.Draw(image)
title = ImageFont.truetype(args.font, 30)
body = ImageFont.truetype(args.font, 18)
small = ImageFont.truetype(args.font, 15)
draw.text((35, 18), args.title, font=title, fill=ink)
draw.text((35, 63), f"ASAP7  ·  Top view  ·  {width:.2f} × {height:.2f} µm", font=body, fill=muted)
view = Image.new("RGB", (view_width, view_height), panel)
layer_draw = ImageDraw.Draw(view, mode="RGBA")
for layer, polygons in source["layers"].items():
    color = palette[layer]
    rgb = tuple(int(color[i:i + 2], 16) for i in (1, 3, 5))
    for polygon in polygons:
        points = [
            (round((x * dbu - left) * scale), round((top - y * dbu) * scale))
            for x, y in polygon
        ]
        layer_draw.polygon(points, fill=(*rgb, 170))
px, py = 35, 100
image.paste(view, (px, py))
draw.rectangle((px - 1, py - 1, px + view_width, py + view_height), outline=muted, width=1)

for macro in source.get("macros_um", []):
    x_min, y_min, x_max, y_max = macro["bounds"]
    x1, x2 = (px + (coordinate - left) * scale for coordinate in (x_min, x_max))
    y1, y2 = (py + (top - coordinate) * scale for coordinate in (y_max, y_min))
    draw.rectangle((x1, y1, x2, y2), outline="#f4f7f8", width=2)
    draw.text(((x1 + x2) / 2, (y1 + y2) / 2), macro["label"],
              anchor="mm", fill="#f4f7f8", font=small, stroke_width=2, stroke_fill=panel)

legend_x = px + view_width + 32
draw.text((legend_x, py), "Layers shown", font=body, fill=ink)
for index, layer in enumerate(source["layers"]):
    y = py + 44 + 36 * index
    draw.rounded_rectangle((legend_x, y, legend_x + 38, y + 15), radius=3, fill=palette[layer])
    draw.text((legend_x + 53, y - 3), layer, font=body, fill=ink)

target = width / 5
base = 10 ** math.floor(math.log10(target))
tick = max(x * base for x in (1, 2, 5) if x * base <= target)
x = px + 2
y = py + view_height + 22
distance = round(tick * scale)
draw.line((x, y, x + distance, y), fill=ink, width=3)
for mark in (x, x + distance):
    draw.line((mark, y - 5, mark, y + 5), fill=ink, width=2)
draw.text((x + distance + 11, y - 10), f"{tick:g} µm", fill=ink, font=small)
args.output.parent.mkdir(parents=True, exist_ok=True)
image.save(args.output, optimize=True)
