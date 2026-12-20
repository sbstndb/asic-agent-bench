#!/bin/bash
set -euo pipefail
cd "${SOURCE_ROOT:-/sources}"
bench=${PUBLIC_ROOT:-/bench}
flags=(--binary --timing -j 1 -Wno-fatal --top-module probe --Mdir /tmp/build)
case "$1" in
axi)
  verilator "${flags[@]}" -DSYNTHESIS -I/bench -Iaxi/include -Icommon_cells/include \
    -y common_cells/src -y axi/src -y tech_cells_generic/src/rtl \
    common_cells/src/cc_pkg.sv axi/src/axi_pkg.sv /bench/axi.sv
  /tmp/build/Vprobe
  /tmp/build/Vprobe +hot
  /tmp/build/Vprobe +mixed
  /tmp/build/Vprobe +mixed +moving ;;
cpu)
  prim=ibex/vendor/lowrisc_ip/ip/prim/rtl
  generic=ibex/vendor/lowrisc_ip/ip/prim_generic/rtl
  verilator "${flags[@]}" -Wno-PINMISSING -Iibex/vendor/lowrisc_ip/dv/sv/dv_utils -I"$prim" -y "$prim" -y "$generic" -y ibex/rtl \
    "$prim"/prim_{util,mubi,secded,cipher,count}_pkg.sv "$generic"/prim_ram_1p_pkg.sv \
    ibex/rtl/ibex_{cheriot_pkg,pkg}.sv "$bench/cpu.sv"
  /tmp/build/Vprobe ;;
ibex)
  verilator "${flags[@]}" --assert -Iibex/vendor/lowrisc_ip/ip/prim/rtl \
    ibex/rtl/ibex_fetch_fifo.sv ibex/rtl/ibex_prefetch_buffer.sv "$bench/ibex.sv"
  /tmp/build/Vprobe "${@:2}" ;;
gemmini)
  mkdir -p /tmp/include
  sed 's/^#define gemmini_fence().*/#define gemmini_fence() ((void)0)/' gemmini-rocc-tests/include/gemmini.h >/tmp/include/gemmini.h
  gcc -I/tmp -O2 -I/bench -Igemmini-rocc-tests /bench/gemmini.c -lm -o /tmp/gemmini
  /tmp/gemmini ;;
*) exit 2 ;;
esac
