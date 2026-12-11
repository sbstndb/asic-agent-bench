"""Check for two marked register stages carrying pointers in both directions."""
import json
from pathlib import Path
import sys

module = json.loads(Path(sys.argv[1]).read_text())["modules"]["async_fifo"]
marked = {
    bit
    for net in module["netnames"].values()
    if net.get("attributes", {}).get("async_reg") in ("true", "1")
    for bit in net["bits"]
}
registers = [
    cell["connections"] for cell in module["cells"].values()
    if {"CLK", "D", "Q"} <= set(cell["connections"])
]
clocks = {name: module["ports"][name]["bits"] for name in ("wclk", "rclk")}
pointer_width = 3  # ADDR=2 in this synthesis check.
for source, target in (("wclk", "rclk"), ("rclk", "wclk")):
    upstream = {
        tuple(reg["Q"]) for reg in registers if reg["CLK"] == clocks[source]
    }
    clock = clocks[target]
    first = [
        reg for reg in registers
        if reg["CLK"] == clock and len(reg["Q"]) == pointer_width
        and set(reg["Q"]) <= marked and tuple(reg["D"]) in upstream
    ]
    downstream = [
        reg for reg in registers if reg["CLK"] == clock and set(reg["Q"]) <= marked
    ]
    if not any(a["Q"] == b["D"] for a in first for b in downstream):
        raise SystemExit(f"missing marked two-stage pointer crossing {source} → {target}")
