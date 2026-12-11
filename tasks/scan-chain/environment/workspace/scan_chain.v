module scan_chain(
  input clk, reset, enable, scan_enable, scan_in,
  input [7:0] data,
  output [7:0] value,
  output scan_out
);
  reg [7:0] state;
  assign value = state;
  assign scan_out = 1'b0;

  always @(posedge clk) begin
    if (reset) state <= 8'h00;
    else if (enable) state <= (state + data) ^ 8'h5a;
  end
endmodule
