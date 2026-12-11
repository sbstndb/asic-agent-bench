create_clock -name core -period 4000 [get_ports clk]
set_input_delay 250 -clock core [get_ports {reset req* write* addr* wdata*}]
set_output_delay 250 -clock core [all_outputs]
