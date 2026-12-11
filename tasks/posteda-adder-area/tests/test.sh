#!/usr/bin/env bash
set -eu
mkdir -p /logs/verifier
echo 0 > /logs/verifier/reward.txt
/tests/run.sh
python3 /tests/qualify.py /logs/verifier/physical.json /tests/baseline.json
echo 1 > /logs/verifier/reward.txt
