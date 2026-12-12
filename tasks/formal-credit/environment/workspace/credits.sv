module credits(input clk, send, refund, output reg [2:0] avail = 4);
  always @(posedge clk) begin
    if (send && refund) avail <= avail;
    else if (send && avail != 0) avail <= avail - 1;
    else if (refund && avail != 4) avail <= avail + 1;
  end
endmodule
