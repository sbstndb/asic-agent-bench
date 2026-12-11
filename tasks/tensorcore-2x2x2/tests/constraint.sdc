create_clock -name core -period 2000 [get_ports clk]
set_input_delay 200 -clock core [get_ports {reset in_valid a* b* c* out_ready}]
set_output_delay 200 -clock core [all_outputs]
