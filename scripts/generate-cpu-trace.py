"""Generate architectural records from a pinned Sail RV32 simulator."""
import argparse
import json
from pathlib import Path
import re
import subprocess
import tempfile

SAIL_VERSION = "0.17.1"
INSTRUCTION = re.compile(r"\[(\d+)\] \[M\]: (0x[0-9a-f]+) \((0x[0-9a-f]+)\)", re.I)
REGISTER = re.compile(r"x(\d+) <- (0x[0-9a-f]+)$", re.I)
MEMORY = re.compile(r"mem\[([RW]),(0x[0-9a-f]+)\] (?:->|<-) (0x[0-9a-f]+)$", re.I)

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("sail", type=Path, help=f"Path to sail_riscv_sim {SAIL_VERSION}")
parser.add_argument("elf", type=Path, help="RV32 ELF linked at address zero")
parser.add_argument("--stop-pc", required=True, type=lambda s: int(s, 0))
parser.add_argument("--exit-address", required=True, type=lambda s: int(s, 0))
args = parser.parse_args()
sail = args.sail.resolve(strict=True)
version = subprocess.check_output([sail, "--version"], text=True).strip()
if version.split()[-1] != SAIL_VERSION:
    parser.error(f"expected Sail {SAIL_VERSION}, got {version}")

default_config = subprocess.check_output([sail, "--rv32", "--print-default-config"], text=True)
memory = json.loads(re.sub(r"(?m)^\s*//.*$", "", default_config))["memory"]
ram = next(
    entry for entry in memory["regions"]
    if entry["attributes"]["mem_type"] == "MainMemory" and entry["attributes"]["executable"]
)
ram["base"]["value"] = "0x0"
ram["size"]["value"] = "0x1000"
memory["regions"] = [ram, *(entry for entry in memory["regions"] if entry is not ram)]
with tempfile.TemporaryDirectory() as work:
    config = Path(work) / "memory.json"
    trace = Path(work) / "trace.log"
    config.write_text(json.dumps({"memory": memory}))
    subprocess.run(
        [
            sail, "--rv32", "--config-override", config, "--trace-instr",
            "--trace-gpr", "--trace-mem", "--trace-exception", "--trace-output", trace,
            "--stop-at-pc", hex(args.stop_pc), "--inst-limit", "10000", args.elf.resolve(strict=True),
        ],
        stdout=subprocess.DEVNULL, check=True, timeout=30,
    )
    lines = trace.read_text().splitlines()

records = []
for line in lines:
    if match := INSTRUCTION.match(line):
        index, pc, opcode = match.groups()
        if int(index) != len(records):
            parser.error(f"non-contiguous instruction index: {line}")
        records.append(dict(pc=int(pc, 16), instruction=int(opcode, 16), register_write=None, memory_access=None))
    elif records and (match := REGISTER.fullmatch(line)):
        register, value = (int(value, 0) for value in match.groups())
        if register:
            records[-1]["register_write"] = dict(register=register, value=value)
    elif records and (match := MEMORY.fullmatch(line)):
        operation, address, value = match.groups()
        records[-1]["memory_access"] = dict(
            operation={"R": "read", "W": "write"}[operation.upper()],
            address=int(address, 0), value=int(value, 0),
        )
    elif re.search(r"exception|trap", line, re.I):
        parser.error(f"unexpected exception in trace: {line}")

if not records or records[0]["pc"] != 0:
    parser.error("trace did not start at address zero")
exit_store = records[-1]["memory_access"]
if not exit_store or exit_store["operation"] != "write" or exit_store["address"] != args.exit_address:
    parser.error("trace did not end with a write to the requested exit address")
print(json.dumps({"reference": f"Sail RISC-V {SAIL_VERSION}", "instructions": records}, indent=2))
