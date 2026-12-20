"""Generate branch-heavy RV32IM programs with independently computed store traces."""
from pathlib import Path
import random


def generate(directory: Path, seed: int, count: int):
    rng = random.Random(seed)
    for index in range(count):
        name = directory / f"trace-{index:03d}"
        # x1 = accumulator, x2 = MMIO base, x3 = operand, x4 = loop count
        acc = rng.randrange(1, 2048)
        code = [0x20137, acc << 20 | 0x93, (64 << 20) | 0x213]
        loop = len(code)
        ops = []
        for _ in range(rng.randint(3, 10)):
            operand = rng.randrange(1, 2048)
            funct = rng.choice([0, 4, 6, 7])
            skip_zero = rng.randrange(2)
            # Derive a bit, conditionally skip an add, then use an M operation.
            bit = 1 << rng.randrange(10)
            code += [bit << 20 | 0xf293, 0x28463 | skip_zero << 12,
                     operand << 20 | 0x8093, operand << 20 | 0x193,
                     0x23080b3 | funct << 12, 0x112423]
            ops.append((bit, skip_zero, operand, funct))
        code.append(0xfff20213)
        offset = 4 * (loop - len(code))
        code.append(0x21063 | ((offset >> 12 & 1) << 31) | ((offset >> 5 & 63) << 25)
                    | ((offset >> 1 & 15) << 8) | ((offset >> 11 & 1) << 7))
        code += [0x12023, 0x6f]  # report successful termination, spin
        trace = []
        for _ in range(64):
            for bit, skip_zero, operand, funct in ops:
                if bool(acc & bit) != skip_zero:
                    acc = (acc + operand) & 0xffffffff
                # MUL, DIV (signed), REM, REMU. Division rounds toward zero.
                signed = acc if acc < 2**31 else acc - 2**32
                quotient = abs(signed) // operand * (-1 if signed < 0 else 1)
                acc = {0: acc * operand, 4: quotient, 6: signed - quotient * operand,
                       7: acc % operand}[funct] & 0xffffffff
                trace.append(acc)
        name.with_suffix(".hex").write_text("@20\n" + "".join(f"{n:08x}\n" for n in code))
        name.with_suffix(".expected").write_text("".join(f"{n:08x}\n" for n in trace))
        name.with_suffix(".seed").write_text(str(rng.randrange(1, 2**31)))
