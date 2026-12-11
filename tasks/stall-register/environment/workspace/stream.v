module stream(input clk, reset, in_valid, out_ready,
  input [7:0] in_data, output in_ready, output reg out_valid,
  output reg [7:0] out_data);
  assign in_ready = !out_valid || out_ready;
  always @(posedge clk) begin
    if (reset) out_valid <= 0;
    else if (in_ready) out_valid <= in_valid;
    if (in_valid) out_data <= in_data;
  end
endmodule
