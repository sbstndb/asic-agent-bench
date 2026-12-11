module ram(input clk, reset, valid, input [7:0] addr,
           output ready, output [31:0] data);
  reg [2:0] busy[0:3];
  reg [5:0] row[0:3];
  reg [3:0] open;
  wire [1:0] bank = addr[1:0];
  assign ready = busy[bank] == 0;
  assign data = {4{addr}} ^ 32'h13579bdf;
  integer i;
  always @(posedge clk) begin
    if (reset) begin
      open <= 0;
      for (i=0;i<4;i=i+1) busy[i] <= 0;
    end else begin
      for (i=0;i<4;i=i+1)
        if (busy[i]!=0) busy[i] <= busy[i]-1'b1;
      if (valid && ready) begin
        busy[bank] <= open[bank] && row[bank]==addr[7:2] ? 1 : 5;
        open[bank] <= 1;
        row[bank] <= addr[7:2];
      end
    end
  end
endmodule
