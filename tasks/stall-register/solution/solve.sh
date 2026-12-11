#!/usr/bin/env bash
set -eu
cd /workspace
sed -i 's/if (in_valid) out_data/if (in_valid \&\& in_ready) out_data/' stream.v
