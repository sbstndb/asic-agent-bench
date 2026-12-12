#!/usr/bin/env bash
set -euo pipefail
mkdir -p /logs/verifier
echo 0 > /logs/verifier/reward.txt
cd "$(mktemp -d)"
timeout 75 python3 /tests/check.py
echo 1 > /logs/verifier/reward.txt
