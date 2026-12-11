#!/usr/bin/env bash
# Save an explicit proposal for review after the session.
set -euo pipefail
if [[ ${1:-} == --help || ${1:-} == -h ]]; then
    echo "Usage: bench-submit [label]"
    echo "Save the current workspace for review. The final workspace is graded separately."
    exit 0
fi
if (( $# > 1 )); then
    echo "Usage: bench-submit [label]" >&2
    exit 2
fi
cd /workspace
directory=.bench-submissions
mkdir -p "$directory"
temporary=$(mktemp "$directory/.proposal.XXXXXX")
trap 'rm -f -- "$temporary"' EXIT
tar --sort=name --mtime=@0 --owner=0 --group=0 \
    --exclude='./.git' --exclude='./.bench-submissions' --exclude='./logs/eda-flow.jsonl' \
    -cf "$temporary" .
read -r digest _ < <(sha256sum "$temporary")
stamp=$(date -u +%s%N)
id="$stamp-$digest"
printf '%s\n' "${1:-}" > "$directory/$id.label"
mv "$temporary" "$directory/$id.tar"
printf '%s\n' "$id"
