#!/usr/bin/env bash
set -euo pipefail
ulimit -c 0
mkdir -p /logs/verifier
echo 0 > /logs/verifier/reward.txt
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp /workspace/model.hpp "$work/"
cp /tests/check.cpp "$work/"
cd "$work"
timeout 60 g++ -std=c++17 -Wall -Wextra check.cpp -lsystemc -pthread -o check
timeout 10 ./check | tee trace.log
grep -qx PASS trace.log
echo 1 > /logs/verifier/reward.txt
