import json
from pathlib import Path
import subprocess

out = Path('/logs/verifier')
script = """read_verilog -sv /workspace/codec.sv /tests/miter.sv
prep -top miter -flatten
check -assert
select -assert-none t:$assume t:$dff t:$dlatch
sat -verify -set-def-inputs -prove good 1 -show-inputs -dump_vcd /logs/verifier/failure.vcd
"""
subprocess.run(['yosys', '-Q', '-p', script], check=True)
(out/'functional.json').write_text(json.dumps({'width': 8, 'input_pairs': 65536, 'proved': True}))
