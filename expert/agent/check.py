"""Public static checks. A clean report still needs semantic review."""
from pathlib import Path
import re
import sys


def issues(original, candidate):
    if {p.name for p in original.iterdir()} != {p.name for p in candidate.iterdir()}:
        yield "Keep the original RTL file list"
    for src in original.iterdir():
        dst = candidate / src.name
        if not dst.is_file() or dst.is_symlink():
            yield f"Expected regular file {dst.name}"
            continue
        def extract(path):
            text = re.sub(r"//[^\n]*|/\*.*?\*/", "", path.read_text(), flags=re.S)
            return re.sub(r"\s+", "", text)
        old, new = extract(src), extract(dst)
        if old == new:
            continue
        if src.name in {"ibex_top.sv", "ibex_core.sv", "ibex_if_stage.sv", "ibex_id_stage.sv"}:
            if old.partition(");")[0] != new.partition(");")[0]:
                yield f"Changed module header in {src.name}"
        if re.findall(r"\.BranchPredictor\([^)]*\)", old) != re.findall(r"\.BranchPredictor\([^)]*\)", new):
            yield f"Changed BranchPredictor wiring in {src.name}"


if __name__ == "__main__":
    failures = list(issues(Path("/opt/upstream/rtl"), Path("/workspace/ibex/rtl")))
    print("\n".join(failures) or "File list, header and predictor wiring checks passed")
    sys.exit(bool(failures))
