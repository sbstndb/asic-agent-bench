"""Select the pinned Chisel classes needed for the isolated INT8 experiments."""
from pathlib import Path
import sys
import re

source = Path(sys.argv[1]) / "gemmini/src/main/scala/gemmini"
out = Path(sys.argv[2]) / "src/main/scala"
out.mkdir(parents=True, exist_ok=True)


def read(name):
    return (source / (name + ".scala")).read_text()


def section(name, start, end):
    text = read(name)
    i = text.index(start)
    return text[i:text.index(end, i)]


def write(name, text):
    (out / (name + ".scala")).write_text(text)


for name in ["BeatMerger", "Util", "Tile", "PE", "Dataflow", "DMACommandTracker"]:
    write(name, read(name))
imports = "package gemmini\nimport chisel3._\nimport chisel3.util._\n"
write("Entry", imports + section("XactTracker", "class XactTrackerEntry", "class XactTrackerAllocIO"))
write("Bank", imports + section("SharedExtMem", "class ExtMemIO", "class ExtSpadMemIO")
      + section("Scratchpad", "class ScratchpadReadReq", "class MxRequantizerAccMemDataOut")
      + section("Scratchpad", "class ScratchpadBank", "class Scratchpad[T"))
# SInt.mac_mx dispatches to integer MAC. Do not compile the unused floating-point units.
write("Arithmetic", imports + section("Arithmetic", "abstract class Arithmetic[", "object MxFType")
      + "object Arithmetic {\n" + section("Arithmetic", "  implicit object SIntArithmetic", "      override def divider")
      + "\n    }\n  }\n}\n")
mesh = read("Mesh").replace("import mxgen.{MxTypeBundle, requiredPEMode}", "")
mesh = mesh[:mesh.index("  // Format code")] + "  require(!use_mx_scaling)\n" + mesh[mesh.index("  // Chain tile_a_out"):]
mesh, count = re.subn(r"\(if \(use_mx_scaling\) \{.*?\} else \{\n(.*?)\n        \}\)", r"\1", mesh, flags=re.S)
if count != 3:
    raise ValueError("Unexpected MX specialization")
write("Mesh", mesh)
