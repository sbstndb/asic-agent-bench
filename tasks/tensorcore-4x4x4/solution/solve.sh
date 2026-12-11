#!/usr/bin/env bash
set -eu
cd /workspace
cp /solution/mixed_tensor.sv .
cp /solution/{config.mk,constraint.sdc,run-flow.sh} .
cp /solution/timing.hpp .
