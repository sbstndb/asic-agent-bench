#!/usr/bin/env bash
set -eu
cd /workspace
sed -i "s/count <= count + 1'b1;/count <= count == 6 ? 0 : count + 1'b1;/" counter.v
