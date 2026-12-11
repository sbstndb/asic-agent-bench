"""Adapt Sail architectural records to the Icarus scoreboard's input format."""
import json
from pathlib import Path
import sys

source, output = map(Path, sys.argv[1:])
rows = json.loads(source.read_text())["instructions"]
retire = []
memory = []
for row in rows:
    reg = row["register_write"]
    access = row["memory_access"]
    store = access if access and access["operation"] == "write" else None
    retire.append((
        row["pc"], row["instruction"], int(reg is not None),
        reg["register"] if reg else 0, reg["value"] if reg else 0,
        int(store is not None), store["address"] if store else 0, store["value"] if store else 0,
        int(access is not None),
    ))
    if access:
        memory.append((int(store is not None), access["address"], access["value"]))
for name, records in (("retire", retire), ("memory", memory)):
    (output / name).write_text("".join(
        " ".join(f"{value:x}" for value in record) + "\n" for record in records
    ))
