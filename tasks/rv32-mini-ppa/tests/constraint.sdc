create_clock -name core_clock -period 4000 [get_ports clk]
set_input_delay 250 -clock core_clock [get_ports {reset i_req_ready i_rsp_valid i_rdata* d_req_ready d_rsp_valid d_rdata*}]
set_output_delay 250 -clock core_clock [all_outputs]
