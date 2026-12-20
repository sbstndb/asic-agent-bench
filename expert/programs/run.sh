#!/bin/bash
set -eu
cd /sources
prim=ibex/vendor/lowrisc_ip/ip/prim/rtl
generic=ibex/vendor/lowrisc_ip/ip/prim_generic/rtl
verilator --binary --timing -j 1 -Wno-fatal --top-module probe --Mdir /tmp/build \
  -Wno-PINMISSING -Iibex/vendor/lowrisc_ip/dv/sv/dv_utils -I"$prim" -y "$prim" -y "$generic" -y ibex/rtl \
  "$prim"/prim_{util,mubi,secded,cipher,count}_pkg.sv "$generic"/prim_ram_1p_pkg.sv \
  ibex/rtl/ibex_{cheriot_pkg,pkg}.sv /suite/system.sv >&2
rc=0
for image in /programs/*.hex; do
  for latency in 1 3 5; do
    echo "RUN ${image##*/} $latency"
    timeout 25 /tmp/build/Vprobe "+image=$image" "+latency=$latency" || rc=1
  done
done
exit "$rc"
