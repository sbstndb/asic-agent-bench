#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
out=$(realpath "${1:?Supply the completed run directory}")
for pdk in gt2n asap7; do
    docker run --rm --network none --cpus 1 --memory 1g \
        -v "$out:/work:ro" -v "$here/../../scripts/export-route.py:/export.py:ro" \
        -e PDK="$pdk" --entrypoint bash asic-agent-bench-physical:local -ec '
        cd "/work/results/$PDK/gcd/base"
        lyp=gt2.lyp
        if [ "$PDK" = asap7 ]; then lyp=KLayout/asap7.lyp; fi
        python3 /export.py 6_final.gds 6_final.def "$ORFS_FLOW/platforms/$PDK/$lyp" gcd
        ' > "$out/$pdk.geometry.json"
done
python3 "$here/plot.py" "$out"
