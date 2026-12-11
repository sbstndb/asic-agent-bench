#!/usr/bin/env bash
set -eu
cd /workspace
sed -i 's/assign scan_out = 1\x27b0;/assign scan_out = state[7];/;
        /if (reset) state/a\    else if (scan_enable) state <= {state[6:0], scan_in};' scan_chain.v
