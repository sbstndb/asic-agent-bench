"""Generate bit-exact reference vectors for each round of the dot product."""
from fractions import Fraction
from pathlib import Path
import random
import sys


def fp8(code):
    sign = -1 if code & 0x80 else 1
    exponent = (code >> 3) & 15
    significand = code & 7
    if not exponent:
        return sign * Fraction(significand, 512)
    return sign * (8 + significand) * Fraction(2) ** (exponent - 10)


def fp32(code):
    sign = -1 if code >> 31 else 1
    exponent = (code >> 23) & 255
    significand = code & ((1 << 23) - 1)
    if not exponent:
        return sign * significand * Fraction(2) ** -149
    return sign * ((1 << 23) | significand) * Fraction(2) ** (exponent - 150)


def round32(value):
    sign = int(value < 0) << 31
    value = abs(value)
    relative = value * (1 << 149)
    assert relative.denominator == 1
    fixed = relative.numerator
    leading = fixed.bit_length() - 1
    if leading < 23:
        return sign | fixed
    exponent = leading - 22
    shift = leading - 23
    quotient, remainder = divmod(fixed, 1 << shift)
    if remainder * 2 > 1 << shift or (
        remainder * 2 == 1 << shift and quotient & 1
    ):
        quotient += 1
    if quotient == 1 << 24:
        quotient >>= 1
        exponent += 1
    return sign | (exponent << 23) | (quotient & ((1 << 23) - 1))


def fp_step(a, b, c):
    product = fp8(a) * fp8(b)
    value = fp32(c) + product
    if value == 0:
        both_negative_zero = c == 0x80000000 and not product and (a ^ b) & 128
        return 0x80000000 if both_negative_zero else 0
    return round32(value)


def integer(byte):
    return byte - 256 if byte >= 128 else byte


def pack(values, width):
    return sum(value << (i * width) for i, value in enumerate(values))


def calculate(a, b, c, mode):
    result = c.copy()
    for i in range(4):
        for j in range(4):
            position = 4 * i + j
            for k in range(4):
                x, y = a[4 * i + k], b[4 * k + j]
                if mode:
                    result[position] = fp_step(x, y, result[position])
                else:
                    product = integer(x) * integer(y)
                    result[position] = (result[position] + product) & 0xffffffff
    return result


def vectors():
    yield [128] * 16, [127] * 16, [0x80000000, 0x7fffffff] * 8, 0
    yield [0x80] * 16, [0x38] * 16, [0x80000000, 0] * 8, 1
    yield [1] * 16, [1] * 16, [0x42800000, 0x42800001, 0x42000000, 0] * 4, 1
    yield [0x7e] * 16, [0x7e, 0xfe, 0xfe, 0x7e] * 4, [1, 0x7f7fffff] * 8, 1
    yield [0x38, 0, 0, 0] * 4, [0xb8] * 16, [0x3f800000] * 16, 1
    yield [0x80] * 16, [0x38] * 16, [1, 0x80000001, 0x007fffff, 0x807fffff] * 4, 1
    rng = random.Random(409339)
    fp8_codes = [i for i in range(256) if (i & 127) != 127]
    fp32_special = [0, 1, 0x80000000, 0x80000001, 0x00800000, 0x7f7fffff, 0xff7fffff]
    for i in range(74):
        mode = i % 2
        codes = fp8_codes if mode else range(256)
        a, b = [rng.choices(codes, k=16) for _ in range(2)]
        if mode:
            c = [rng.getrandbits(32) for _ in range(16)]
            c = [x if (x >> 23) & 255 != 255 else 0 for x in c]
            c[0] = rng.choice(fp32_special)
        else:
            c = [rng.getrandbits(32) for _ in range(16)]
        yield a, b, c, mode


if __name__ == "__main__":
    with Path(sys.argv[1]).open("w") as file:
        for a, b, c, mode in vectors():
            result = calculate(a, b, c, mode)
            vector = pack(result, 32) | (pack(c, 32) << 512) | (pack(b, 8) << 1024) | (
                pack(a, 8) << 1152
            ) | (mode << 1280)
            print(f"{vector:0321x}", file=file)
