# Processor benchmark oracle example

Run the three-word sum with the Sail RISC-V 0.17.1 Linux x86-64 release
and Clang with LLD. The assembler program uses the candidate benchmark's
reset PC of zero and writes the result to address 0x200.

```sh
clang --target=riscv32 -march=rv32i -mabi=ilp32 -nostdlib -fuse-ld=lld \
  -Wl,-T,examples/cpu/layout.ld examples/cpu/sum.S -o /tmp/asic-bench-sum.elf
python3 scripts/generate-cpu-trace.py /path/to/sail_riscv_sim \
  /tmp/asic-bench-sum.elf --stop-pc 0x24 --exit-address 0x200
```

The expected result is 19 retired instructions and a final write of 27.
The generator records architectural effects, including data reads and
writes. The [RTL bench](../../tasks/rv32-mini/tests/) supplies handshake delays and
measures cycles under two memory profiles.

The benchmark also uses a control-and-data program in `tasks/rv32-mini/tests/control.S`.
To regenerate its fixtures, assemble it with the same linker script, pass
`--stop-pc 0x44 --exit-address 0x200` to the trace generator, and extract the
ELF's `.text` section. The fixture hex files contain one little-endian-decoded
32-bit word per line, followed by a zero at word index `0x3ff` to mark the
end of the testbench's memory. The public sum program uses stop PC `0x24`.

[Sail RISC-V 0.17.1](https://github.com/riscv/sail-riscv/releases/tag/0.17.1)

The functional RV32 Mini suite also runs [offset.S](../../tasks/rv32-mini/tests/offset.S).
Assemble with the same linker script and generate the trace with
`--stop-pc 0x14 --exit-address 0x200`. The store and load use a displacement
of −128 from 0x680. Both must address 0x600. The final store writes
0xffffffdb to 0x200. The separate PPA task retains its original cycle budgets.
