#!/usr/bin/env bash
# Run once inside a clean, provisioned VM with no provider credentials.
set -euo pipefail
cd "$(dirname "$0")"
for spec in \
    "codex 0.177.1 codex @openai/codex" \
    "claude-code 2.1.341 claude @anthropic-ai/claude-code" \
    "pi 1.9.1 pi @earendil-works/pi-coding-agent" \
    "opencode 1.19.6 opencode opencode-ai"
do
    read -r name version cli package <<< "$spec"
    tag="$name-$version"
    rtl="asic-agent-bench-rtl:$tag"
    if [[ ${1:-} == lean ]]; then
        lean="asic-agent-bench-lean:$tag"
        docker build --progress plain --build-arg "RTL=$rtl" --build-arg BASE=asic-agent-bench-lean:local \
            -t "$lean" - < harness-physical.Dockerfile
        docker run --rm --network none --entrypoint "$cli" "$lean" --version | grep -F "$version"
        continue
    fi
    if [[ ${1:-} != systemc ]]; then
        docker build --progress plain --build-arg "PACKAGE=$package" --build-arg "VERSION=$version" \
            -t "$rtl" - < harness.Dockerfile
        physical="asic-agent-bench-physical:$tag"
        docker build --progress plain --build-arg "RTL=$rtl" -t "$physical" - < harness-physical.Dockerfile
    fi
    systemc="asic-agent-bench-systemc:$tag"
    docker build --progress plain --build-arg "RTL=$rtl" --build-arg BASE=asic-agent-bench-systemc:local \
        -t "$systemc" - < harness-physical.Dockerfile
    for image in "$rtl" "asic-agent-bench-physical:$tag" "$systemc"; do
        docker run --rm --network none --entrypoint "$cli" "$image" --version | grep -F "$version"
    done
done
