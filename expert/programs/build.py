"""Compile the pinned upstream ISA tests and integer kernels with a bare-metal runtime."""
from pathlib import Path
import argparse
import hashlib
import json
import subprocess
import struct

here = Path(__file__).resolve().parent
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("sources", type=Path)
parser.add_argument("output", type=Path)
args = parser.parse_args()
root = args.sources.resolve()
subprocess.run(["python3", here.parent / "prepare.py", "--check", root], check=True)
vendor = root / "ibex/vendor"
tests = vendor / "riscv-tests"
out = args.output.resolve()
out.mkdir()
(out / "string.h").write_text("#include <stddef.h>\nvoid *memcpy(void *, const void *, size_t);\n")
(out / "assert.h").write_text("/* No assert calls in the selected kernels. */\n")
manifest = {}
for group in ("rv32ui", "rv32um", "rv32uc", "benchmarks"):
    if group == "benchmarks":
        programs = {key: sorted((tests / group / key).glob("*.c")) + [here / "start.S", here / "runtime.c"]
                    for key in ("median", "multiply", "qsort", "rsort", "towers", "vvadd")}
    else:
        programs = {p.stem: [p] for p in sorted((tests / "isa" / group).glob("*.S"))}
    for name, sources in programs.items():
        key = group + "-" + name
        arch = "rv32imc" if group in ("benchmarks", "rv32uc") else "rv32im"
        raw = out / (key + ".bin")
        subprocess.run(["clang", "--target=riscv32", "-march=" + arch + "_zicsr_zifencei",
                        "-mabi=ilp32", "-O2", "-ffreestanding", "-fuse-ld=lld",
                        "-nostdlib", "-Wl,--no-relax,--oformat=binary", "-T", here / "link.ld",
                        "-I", here, "-I", out, "-I", tests / "isa/macros/scalar",
                        "-I", tests / "benchmarks/common", "-I", vendor / "riscv-test-env",
                        *sources, "-o", raw], check=True)
        data = raw.read_bytes()
        manifest[key] = hashlib.sha256(data).hexdigest()
        words = struct.iter_unpack("<I", data + bytes(-len(data) % 4))
        (out / (key + ".hex")).write_text("@20\n" + "".join(f"{word:08x}\n" for word, in words))
(out / "sha256.json").write_text(json.dumps(manifest, indent=2) + "\n")
print(len(manifest), "programs built")
