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
writes. The RTL bench will supply handshake delays and measure cycles.

[Sail RISC-V 0.17.1](https://github.com/riscv/sail-riscv/releases/tag/0.17.1)
