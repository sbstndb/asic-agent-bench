#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
yosys -Q -T -p 'read_verilog -formal -sv arbiter.sv monitor.sv formal_top.sv;
    prep -top formal_top -flatten;
    chformal -assume -remove;
    select -assert-any t:$assert;
    sat -seq 2 -tempinduct -maxsteps 12 -set-at 1 reset 1 -set-def-inputs -prove-asserts -verify'
