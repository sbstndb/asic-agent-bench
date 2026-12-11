#!/usr/bin/env bash
# Audit the reference scoreboard against single stuck-at storage-output mutations.
set -euo pipefail
reference=${1:-/workspace/scan_chain.v}
testbench=$(dirname "$0")/tb.sv
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
for bit in {0..7}; do
    mask=$((1 << bit))
    for level in 0 1; do
        if (( level == 0 )); then
            transform="state \& 8'd$((255 ^ mask))"
        else
            transform="state | 8'd$mask"
        fi
        sed -e "/assign value = state;/c\  wire [7:0] sensed = $transform;\n  assign value = sensed;" \
            -e 's/assign scan_out = state/assign scan_out = sensed/' \
            -e 's/{state\[6:0\], scan_in}/{sensed[6:0], scan_in}/' \
            -e 's/(state + data)/(sensed + data)/' \
            "$reference" > "$work/mutant.v"
        iverilog -g2012 -s tb -o "$work/sim" "$work/mutant.v" "$testbench"
        if vvp "$work/sim" > "$work/result"; then
            echo "Undetected stuck-at-$level on bit $bit" >&2
            exit 1
        fi
        grep -q '^FATAL:' "$work/result"
    done
done
echo 'Detected all 16 stuck-at storage-output mutations'
