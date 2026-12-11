# Normalize OpenROAD report units

Fix report.py. Running python3 report.py PATH must read a JSON object with
numeric area_um2, slack_ps and wirelength_um and emit a JSON object with
area_mm2, slack_ns and wirelength_mm. Reject missing, boolean or non-finite
values with a nonzero exit status. Preserve negative slack and zero.
