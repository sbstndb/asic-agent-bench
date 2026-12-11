#!/usr/bin/env bash
set -eu
cd /workspace
sed -i "s/{1'b0,a} + {1'b0,b}/a + b/" add.v
