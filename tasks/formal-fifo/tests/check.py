import json
from pathlib import Path
import subprocess

out = Path('/logs/verifier')
properties = ['init_ok', 'safe', 'preserved']
for prop in properties:
    script = f"""read_verilog -sv /workspace/relation.sv /tests/step.sv
prep -top step -flatten
check -assert
select -assert-none t:$assume t:$dff t:$dlatch
sat -verify -set-def-inputs -prove {prop} 1 -show-inputs -dump_vcd /logs/verifier/{prop}.vcd
"""
    subprocess.run(['yosys','-Q','-p',script],check=True)
(out/'functional.json').write_text(json.dumps({'proved': properties}))
