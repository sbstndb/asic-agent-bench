#!/usr/bin/env bash
set -eu
mkdir -p /logs/verifier
echo 0 > /logs/verifier/reward.txt
cd /workspace
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
python3 /tests/run-candidate.py candidate.json "$tmp/flow" finish
cp "$tmp/flow/reports/asap7/gcd/base/metadata.json" /logs/verifier/physical.json
python3 /tests/qualify.py /logs/verifier/physical.json /tests/baseline-metrics.json
echo 1 > /logs/verifier/reward.txt
