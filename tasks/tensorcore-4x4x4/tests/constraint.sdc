create_clock -name core -period 20000 [get_ports clk]
set_input_delay 200 -clock core [get_ports {reset in_valid mode_fp8 a* b* c* out_ready}]
set_output_delay 200 -clock core [all_outputs]
