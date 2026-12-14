"""Plot M2 to M5 polygons from both GDS files with one physical scale."""
import json
from pathlib import Path
import sys

from PIL import Image, ImageDraw, ImageFont

out = Path(sys.argv[1])
data = {name: json.loads((out / f"{name}.geometry.json").read_text())
        for name in ("asap7", "gt2n")}
scale = 620 / max(max(d["die_um"][2:]) for d in data.values())
img = Image.new("RGB", (1400, 850), "#0b1927")
draw = ImageDraw.Draw(img)
colors = {"M2": "#63a6da", "M3": "#efaa68", "M4": "#42c5a6", "M5": "#b393ed"}


def label(x, y, text, size, color="#e6f4fc"):
    font = ImageFont.truetype("DejaVuSans.ttf", size)
    draw.text((x, y), text, font=font, fill=color)


for x, (name, d) in zip((50, 730), data.items()):
    x0, y0, w, h = d["die_um"]
    assert x0 == y0 == 0
    label(x, 26, name.upper(), 34)
    label(x, 77, f"{w:.3f} × {h:.3f} µm", 23, "#b2c7d9")
    bottom = 751
    unit = d["database_unit_um"] * scale
    draw.rectangle((x, bottom - h*scale, x+w*scale, bottom), fill="#06101b", outline="#bed0dd")
    for layer, color in colors.items():
        for poly in d["layers"].get(layer, []):
            draw.polygon([(round(x + a*unit), round(bottom - b*unit)) for a,b in poly], fill=color)
for index, (layer, color) in enumerate(colors.items()):
    x = 50 + index*147
    draw.rectangle((x, 795, x+40, 810), fill=color)
    label(x+55, 787, layer, 22)
draw.line((730, 802, 730+5*scale, 802), fill="white", width=5)
label(750+5*scale, 786, "5 µm", 24)
img.save(out / "gcd.png")
