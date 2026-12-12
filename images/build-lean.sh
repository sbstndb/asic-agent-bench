#!/usr/bin/env bash
# Optional incremental extension over the RTL image. No package install during a trial.
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
version=4.22.0
archive=${LEAN_ARCHIVE:-$tmp/lean.tar.zst}
if [[ -z ${LEAN_ARCHIVE:-} ]]; then
    curl -fsSL --retry 3 "https://github.com/leanprover/lean4/releases/download/v$version/lean-$version-linux.tar.zst" -o "$archive"
fi
echo "85097a4d659fe388193a5efb0c413b880e101f1290cc41d00eb60847b18f064e  $archive" | sha256sum -c -
mkdir "$tmp/lean"
tar -I 'zstd -T1' --strip-components=1 -xf "$archive" -C "$tmp/lean" \
    --exclude='*.a' --exclude='*.ilean' --exclude='*.c' --exclude='*/src/*' \
    --exclude='*/lib/lean/Lake*' --exclude='*/lib/lean/Leanc*' \
    --wildcards '*/bin/lean' '*/bin/cadical' '*/lib/lean/*' '*/LICENSE*'
mkdir "$tmp/runtime"
tar -I 'zstd -T1' --strip-components=2 -xf "$archive" -C "$tmp/runtime" --wildcards '*/lib/libc++*.so.1*' '*/lib/libunwind.so.1*' '*/lib/libatomic.so.1*'
docker build --platform linux/amd64 -t asic-agent-bench-lean:local -f images/lean.Dockerfile "$tmp"
