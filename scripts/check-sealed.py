"""Audit the agent-facing bundle without starting a VM or contacting a model."""
import hashlib
from pathlib import Path
import tempfile
import subprocess
import sys
import tomllib

from brief import read_brief

root = Path(__file__).resolve().parents[1]
tasks = root / "tasks"
for task in sorted(tasks.glob("*/task.toml")):
    source = task.parent
    with tempfile.TemporaryDirectory() as temp:
        dest = Path(temp)/"bundle"
        subprocess.run([sys.executable, root/"scripts/seal-task.py",source.name,dest],check=True)
        assert {p.name for p in dest.iterdir()} == {"task.toml","instruction.md","environment","tests"}
        assert (dest/"task.toml").read_bytes() == task.read_bytes()
        assert tomllib.loads(task.read_text())["agent"]["timeout_sec"] > 0
        assert list((dest/"tests").iterdir()) == [dest/"tests/test.sh"]
        assert (dest/"tests/test.sh").read_text() == (
            "#!/bin/bash\nmkdir -p /logs/verifier\necho 0 > /logs/verifier/reward.txt\n"
        )
        expected = read_brief(root/"docs/tasks"/(source.name+".html"))
        assert (dest/"instruction.md").read_text() == expected + (
            "\nOptional: run `bench-submit [label]` to preserve an intermediate source proposal for review."
            " The final workspace remains the official submission.\n"
        )
        forbidden = {hashlib.sha256(p.read_bytes()).digest() for p in (source/"tests").rglob("*")
                     if p.is_file() and p.suffix in {".py",".sh",".cpp",".tcl",".hex",".json"}}
        for path in dest.rglob("*"):
            assert not path.is_symlink() and path.name not in {".git", "__pycache__", "solution", ".env"}
            if path.is_file() and path.is_relative_to(dest/"environment/workspace"):
                # Public implementation helpers used by run-flow.sh. The grader
                # supplies its own immutable copy. These helpers do not grade results.
                if (source.name, path.name) in {
                    ("tcm-macro", "placement.py"),
                    ("crossbar-8x8", "repair.tcl"),
                    ("crossbar-8x8", "route-margin.tcl"),
                }:
                    assert path.read_bytes() == (source/"tests"/path.name).read_bytes()
                    continue
                assert hashlib.sha256(path.read_bytes()).digest() not in forbidden, path
        print(source.name, "OK")
