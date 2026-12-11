"""Render selected, unmodified VCD signals over a simulation-time interval."""
import argparse
from html import escape
from pathlib import Path

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("vcd", type=Path)
parser.add_argument("output", type=Path)
parser.add_argument("--scope", default="tb")
parser.add_argument("--start", type=int, required=True)
parser.add_argument("--end", type=int, required=True)
parser.add_argument("--step", type=int, required=True)
parser.add_argument("signals", nargs="+", help="Signal names; suffix :signed or :hex for buses")
args = parser.parse_args()
if not 0 <= args.start < args.end or args.step <= 0:
    parser.error("expected 0 ≤ start < end and a positive step")
signals = [signal.partition(":")[::2] for signal in args.signals]
names = dict(signals)
scope, codes, changes = [], {}, {}
time = 0
with args.vcd.open() as vcd:
    for line in vcd:
        fields = line.strip().split()
        if not fields:
            continue
        command = fields[0]
        if command == "$scope":
            scope.append(fields[2])
        elif command == "$upscope":
            scope.pop()
        elif command == "$var" and ".".join(scope) == args.scope and fields[4] in names:
            width, code, name = fields[2:5]
            codes.setdefault(code, []).append((name, int(width)))
            changes[name] = []
        elif command.startswith("#"):
            time = int(command[1:])
            if time > args.end:
                break
        elif command[0] in "01xXzZbB":
            code, value = (fields[1], command[1:]) if command[0].lower() == "b" else (command[1:], command[0])
            for name, width in codes.get(code, []):
                changes[name].append((time, value.lower(), width))
if missing := names.keys() - changes.keys():
    parser.error(f"Signals absent from {args.scope}: {sorted(missing)}")

left, right, top, row_height = 152, 1000, 55, 37
height = top + row_height * len(signals) + 60
vg = [f'<svg xmlns="http://www.w3.org/2000/svg" width="1030" height="{height}" viewBox="0 0 1030 {height}">',
      '<style>text{font:15px monospace;fill:#16304a}.tick{font-size:13px}.grid{stroke:#dbe3eb}.wave{fill:none;stroke:#156e8b;stroke-width:2}.unknown{stroke:#a64e29;stroke-dasharray:4 4}</style>',
      f'<rect width="1030" height="{height}" fill="#f4f7f8"/>',
      '<text x="20" y="29">Simulation RTL · solution de référence</text>']


def x(value):
    return left + (value - args.start) / (args.end - args.start) * (right - left)


def path(coords, style="wave"):
    points = " ".join(f"{a:.2f},{b:.2f}" for a, b in coords)
    vg.append(f'<polyline class="{style}" points="{points}"/>')


def label(h, v, value, extra=""):
    vg.append(f'<text x="{h:.2f}" y="{v}" {extra}>{escape(str(value))}</text>')


axis = top + len(signals) * row_height
for tick in range(args.start, args.end + 1, args.step):
    vg.append(f'<line class="grid" x1="{x(tick):.2f}" x2="{x(tick):.2f}" y1="{top-10}" y2="{axis}"/>')
    label(x(tick), axis + 21, tick, 'text-anchor="middle" class="tick"')
label((left + right) / 2, axis + 43, "Temps de simulation (unités du banc)", 'text-anchor="middle"')
for index, (name, fmt) in enumerate(signals):
    events = changes[name]
    if not events:
        parser.error(f"No observed changes for {name}")
    width = events[0][2]
    base = top + row_height * index + 12
    label(20, base + 5, name)
    value = "x"
    begin = args.start
    segments = []
    for time, next_value, _ in events:
        if time <= args.start:
            value = next_value
        elif next_value != value:
            segments.append((begin, time, value))
            begin, value = time, next_value
    segments.append((begin, args.end, value))
    previous_y = None
    for start, end, value in segments:
        if start == end:
            continue
        a, b = x(start), x(end)
        unknown = "x" in value or "z" in value
        if width == 1:
            y = base if unknown else base + (7 if value == "0" else -7)
            if previous_y is not None:
                path([(a, previous_y), (a, y)])
            path([(a, y), (b, y)], "wave unknown" if unknown else "wave")
            previous_y = y
        else:
            c = min(4, (b - a) / 3)
            path([(a, base), (a + c, base - 9), (b - c, base - 9), (b, base),
                  (b - c, base + 9), (a + c, base + 9), (a, base)],
                 "wave unknown" if unknown else "wave")
            if unknown:
                rendered = value
            else:
                number = int(value, 2)
                if fmt == "signed" and number >= 2 ** (width - 1):
                    number -= 2 ** width
                rendered = f"{number:0{(width + 3)//4}X}" if fmt == "hex" else str(number)
            if b - a > len(rendered) * 8 + 8:
                label((a + b) / 2, base + 4, rendered, 'text-anchor="middle" class="tick"')
args.output.write_text("\n".join([*vg, "</svg>", ""]), encoding="utf-8")
