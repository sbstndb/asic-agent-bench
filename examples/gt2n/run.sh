#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
out=${1:?Supply a new output directory}
mkdir "$out"
out=$(realpath "$out")
for pdk in gt2n asap7; do
    echo "Routing $pdk"
    docker run --rm --network none --cpus 2 --memory 4g --memory-swap 4g \
        -v "$here:/experiment:ro" -v "$out:/work" -e PDK="$pdk" \
        --entrypoint bash asic-agent-bench-physical:local -ec '
        cd "$ORFS_FLOW"
        sha256sum designs/src/gcd/gcd.v
        args=(DESIGN_CONFIG=/experiment/config.mk PLATFORM="$PDK" WORK_HOME=/work NUM_CORES=2)
        make "${args[@]}" finish
        make "${args[@]}" metadata-generate
        ' > "$out/$pdk.log" 2>&1 || { tail -20 "$out/$pdk.log"; exit 1; }
done
python3 "$here/compare.py" "$out" | tee "$out/comparison.json"
