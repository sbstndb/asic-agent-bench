# Fix the synthesis entry point
The project contains two modules. Update `synth.ys` so running `yosys -s synth.ys`
from this directory writes `netlist.json` for top module `pulse`. Keep the RTL intact.
