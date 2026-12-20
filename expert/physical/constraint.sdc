create_clock -name core -period 1000 [get_ports clk_i]
set_input_delay 200 -clock core [all_inputs -no_clocks]
set_output_delay 200 -clock core [all_outputs]
