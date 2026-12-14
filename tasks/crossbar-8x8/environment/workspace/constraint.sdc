# Local development copy. The controller provides the official wrapper and constraints.
create_clock -name core -period 1000 [get_ports clk]
set_input_delay 250 -clock core [get_ports {reset in_* rsp_ready*}]
set_output_delay 250 -clock core [all_outputs]
