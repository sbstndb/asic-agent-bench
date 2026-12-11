#!/usr/bin/env bash
set -eu
cd /workspace
sed -i 's/-top helper/-top pulse/' synth.ys
