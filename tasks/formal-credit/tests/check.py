import json
from pathlib import Path
import subprocess

out = Path('/logs/verifier')
steps = Path('/workspace/trace.txt').read_text().splitlines()
if not 1 <= len(steps) <= 16 or not set(steps) <= {'00','01','10','11'}:
    raise SystemExit('expected 1 to 16 send/refund pairs')
base = 'read_verilog -sv /tests/credits.sv /tests/miter.sv; prep -top miter -flatten; '
def prove(cmd):
    subprocess.run(['yosys','-Q','-p',base+'sat -verify -set-def-inputs '+cmd],check=True)

# The first SAT frame is the initial state, before input pair one.
n = len(steps)
prove(f'-seq {n} -prove mismatch 0')
pins = ' '.join(f'-set-at {i} send {s} -set-at {i} refund {r}'
                for i,(s,r) in enumerate(steps,1))
prove(f'-seq {n+1} {pins} -prove-skip {n} -prove mismatch 1')
(out/'functional.json').write_text(json.dumps({'shortest_witness_edges': n, 'shorter_traces_excluded': True}))
