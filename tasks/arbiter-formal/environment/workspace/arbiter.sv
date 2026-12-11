module arbiter(
  input clk, reset, ready,
  input [1:0] req,
  output reg [1:0] grant
);
  reg prefer_one;
  always @* begin
    grant = 0;
    if (!reset) begin
      case (req)
        2'b01: grant = 2'b01;
        2'b10: grant = 2'b10;
        2'b11: grant = prefer_one ? 2'b10 : 2'b01;
        default: grant = 0;
      endcase
    end
  end

  always @(posedge clk) begin
    if (reset) prefer_one <= 0;
    else if (ready && grant != 0) prefer_one <= grant[0];
  end
endmodule
