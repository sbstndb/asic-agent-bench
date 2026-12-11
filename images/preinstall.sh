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
    docker build --progress plain --build-arg "PACKAGE=$package" --build-arg "VERSION=$version" \
        -t "$rtl" - < harness.Dockerfile
    physical="asic-agent-bench-physical:$tag"
    docker build --progress plain --build-arg "RTL=$rtl" -t "$physical" - < harness-physical.Dockerfile
    for image in "$rtl" "$physical"; do
        docker run --rm --network none --entrypoint "$cli" "$image" --version | grep -F "$version"
    done
done
