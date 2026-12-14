# Local development copy. The official grader provides immutable constraints.
create_clock -name core -period 2000 [get_ports clk]
set_input_delay 200 -clock core [get_ports {reset node* in_* out_ready*}]
set_output_delay 200 -clock core [all_outputs]
