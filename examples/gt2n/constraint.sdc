create_clock -name core -period 1000 [get_ports clk]
set_clock_uncertainty -setup 50 [get_clocks core]
set_clock_uncertainty -hold 20 [get_clocks core]
set_input_delay -min 60 -clock core [all_inputs -no_clocks]
set_input_delay -max 250 -clock core [all_inputs -no_clocks]
set_output_delay -min -30 -clock core [all_outputs]
set_output_delay -max 250 -clock core [all_outputs]
set_input_transition 50 [all_inputs -no_clocks]
set_input_transition 30 [get_ports clk]
# Same 5 fF load. Native Liberty units are pF for GT2N and fF for ASAP7.
if { $::env(PLATFORM) eq "gt2n" } {
    set_load 0.005 [all_outputs]
} else {
    set_load 5 [all_outputs]
}
