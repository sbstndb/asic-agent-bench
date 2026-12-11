"""Prove the reference and find bounded traces on independently generated RTL mutants."""
import json
from pathlib import Path
import subprocess
import tempfile

tests = Path("/tests")
output = Path("/logs/verifier")
reference = (tests / "reference.sv").read_text()
mutations = {
    "double_grant": ("prefer_one ? 2'b10 : 2'b01", "2'b11"),
    "grant_without_request": ("default: grant = 0;", "default: grant = 2'b01;"),
    "missed_single_request": ("2'b10: grant = 2'b10;", "2'b10: grant = 2'b00;"),
    "advance_during_stall": ("ready && grant != 0", "grant != 0"),
    "ignore_uncontended_transfer": ("ready && grant != 0", "ready && req == 2'b11"),
    "wrong_first_priority": ("if (reset) prefer_one <= 0;", "if (reset) prefer_one <= 1;"),
    "grant_during_reset": ("if (!reset) begin", "if (1'b1) begin"),
}

with tempfile.TemporaryDirectory() as work:
    work = Path(work)
    detected = 0
    for name in ["reference", *mutations]:
        rtl = reference
        if name != "reference":
            before, after = mutations[name]
            if rtl.count(before) != 1:
                raise RuntimeError(f"mutation {name} has no unique replacement")
            rtl = rtl.replace(before, after)
        (work / "arbiter.sv").write_text(rtl)
        proof = (
            "-seq 2 -tempinduct -maxsteps 12 -verify" if name == "reference"
            else "-seq 12 -falsify"
        )
        command = (
            "read_verilog -formal -sv arbiter.sv /workspace/monitor.sv /tests/harness.sv; "
            "prep -top formal_top -flatten; chformal -assume -remove; "
            "select -assert-any t:$assert; "
            f"sat {proof} -set-at 1 reset 1 -set-def-inputs -prove-asserts "
            f"-show req -show grant -show ready -show reset -dump_vcd {name}.vcd"
        )
        result = subprocess.run(
            ["yosys", "-Q", "-T", "-p", command], cwd=work, text=True,
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=15,
        )
        (output / f"{name}.log").write_text(result.stdout)
        if result.returncode:
            raise SystemExit(f"proof check failed: {name}")
        trace = work / f"{name}.vcd"
        if name != "reference":
            if not trace.is_file():
                raise SystemExit(f"no counterexample: {name}")
            (output / trace.name).write_bytes(trace.read_bytes())
            detected += 1
(output / "functional.json").write_text(json.dumps({
    "reference_induction": True, "counterexample_bound_cycles": 12,
    "mutations_detected": detected, "mutations_total": len(mutations),
}, indent=2) + "\n")
