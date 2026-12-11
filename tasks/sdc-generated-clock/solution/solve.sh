#!/usr/bin/env bash
set -eu
cd /workspace
sed -i 's/create_clock -name divided -period 10/create_generated_clock -name divided -source [get_ports core_clk] -divide_by 2/; /set_false_path/d' constraints.sdc
