# Each process loads one RVT view. The SRAM has a single timing abstract.
set platform $::env(ORFS_FLOW)/platforms/asap7
set lib $platform/lib/NLDM
set corner $::env(PVT)
foreach {group suffix} {AO 211120.lib.gz INVBUF 220122.lib.gz OA 211120.lib.gz SIMPLE 211120.lib.gz SEQ 220123.lib} {
    read_liberty $lib/asap7sc7p5t_${group}_RVT_${corner}_nldm_$suffix
}
read_liberty $lib/fakeram7_256x32.lib
read_db $::env(FINAL_DIR)/6_final.odb
read_sdc $::env(CONTRACT)
set_propagated_clock [get_clocks core]
read_spef $::env(FINAL_DIR)/6_final.spef
report_units
puts "coverage [check_setup -verbose]"
report_checks -path_delay min_max -digits 6
report_worst_slack -max -digits 8
report_worst_slack -min -digits 8
report_tns -max -digits 8
report_tns -min -digits 8
report_check_types -max_slew -max_capacitance -violators -digits 6
report_worst_slack_metric
report_worst_slack_metric -hold
report_tns_metric
report_tns_metric -hold
report_erc_metrics
utl::metric_int coverage [check_setup]
