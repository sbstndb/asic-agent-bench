#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
exec "${ORFS_FLOW:?}/../tools/install/OpenROAD/bin/openroad" -no_init -exit run-sta.tcl
