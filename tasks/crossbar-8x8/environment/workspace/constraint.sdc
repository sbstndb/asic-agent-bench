# Block integration contract. ASAP7 standard-cell Liberty units are ps and fF.
create_clock -name core -period 1000 [get_ports clk]
set_clock_uncertainty -setup 50 [get_clocks core]
set_clock_uncertainty -hold 20 [get_clocks core]
set data_inputs [get_ports {reset in_valid* in_req* rsp_ready*}]
set_input_delay -clock core -min 60 $data_inputs
set_input_delay -clock core -max 250 $data_inputs
set_output_delay -clock core -min -30 [all_outputs]
set_output_delay -clock core -max 250 [all_outputs]
set_input_transition 50 $data_inputs
set_input_transition 30 [get_ports clk]
set_load 5 [all_outputs]
