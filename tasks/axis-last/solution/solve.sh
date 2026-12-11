#!/usr/bin/env bash
set -eu
cd /workspace
sed -i "s/2'b10/2'b01/" packet_source.v
