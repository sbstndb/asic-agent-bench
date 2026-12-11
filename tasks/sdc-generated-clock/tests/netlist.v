module timed_block(input core_clk, input data_in, output data_out);
  wire divided_clk, inverted_clk, launch_q, crossed_q;
  sky130_fd_sc_hd__dfxtp_1 divider (.CLK(core_clk), .D(inverted_clk), .Q(divided_clk));
  sky130_fd_sc_hd__inv_1 invert (.A(divided_clk), .Y(inverted_clk));
  sky130_fd_sc_hd__dfxtp_1 launch_ff (.CLK(core_clk), .D(data_in), .Q(launch_q));
  sky130_fd_sc_hd__buf_1 data_buffer (.A(launch_q), .X(crossed_q));
  sky130_fd_sc_hd__dfxtp_1 capture_ff (.CLK(divided_clk), .D(crossed_q), .Q(data_out));
endmodule
