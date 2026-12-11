read_lef $::env(ORFS_FLOW)/platforms/sky130hd/lef/sky130_fd_sc_hd.tlef
read_lef $::env(ORFS_FLOW)/platforms/sky130hd/lef/sky130_fd_sc_hd_merged.lef
read_liberty $::env(ORFS_FLOW)/platforms/sky130hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib
read_verilog netlist.v
link_design timed_block
read_sdc constraints.sdc
report_clock_properties [all_clocks]
report_checks -from [get_pins launch_ff/Q] -to [get_pins capture_ff/D] -format json > crossing.json
