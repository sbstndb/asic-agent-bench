module miter(input clk, send, refund, output mismatch);
  wire [2:0] avail;
  credits impl(clk,send,refund,avail);
  reg [2:0] expected = 4;
  wire issue = send && expected != 0;
  always @(posedge clk)
    expected <= expected - issue + (refund && (expected != 4 || issue));
  assign mismatch = expected != avail;
endmodule
