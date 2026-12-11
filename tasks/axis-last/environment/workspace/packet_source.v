module packet_source(
    input clk, reset, start, tready,
    output tvalid, tlast, output [15:0] tdata, output [1:0] tkeep
);
  reg [1:0] state;
  assign tvalid = state != 0;
  assign tlast = state == 2;
  assign tdata = tlast ? 16'h0033 : 16'h2211;
  assign tkeep = tlast ? 2'b10 : 2'b11;
  always @(posedge clk) begin
    if (reset) state <= 0;
    else if (state == 0 && start) state <= 1;
    else if (tvalid && tready) state <= tlast ? 0 : 2;
  end
endmodule
