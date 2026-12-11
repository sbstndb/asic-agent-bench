module dma(input clk, reset, start, input [7:0] base, stride, width, height,
           input [3:0] blocked, input [31:0] src,
           output reg [7:0] index, output fetch, wr, done,
           output [7:0] addr, output [31:0] data);
  reg [7:0] row, col, left;
  reg [1:0] count;
  reg [7:0] a0,a1;
  reg [31:0] d0,d1;
  wire second = count==2 && blocked[a0[1:0]];
  assign addr = second ? a1 : a0;
  assign data = second ? d1 : d0;
  assign wr = count!=0 && !blocked[addr[1:0]];
  assign fetch = left!=0 && (count<2 || wr);
  assign done = count==0 && left==0;
  always @(posedge clk) begin
    if (reset || start) begin
      index <= 0;
      row <= base;
      col <= 0;
      count <= 0;
      left <= reset ? 0 : width * height;
    end else begin
      if (wr && !second) begin a0 <= a1; d0 <= d1; end
      if (fetch) begin
        if (count==0 || (count==1 && wr)) begin
          a0 <= row + col; d0 <= src;
        end else begin
          a1 <= row + col; d1 <= src;
        end
        index <= index+1'b1;
        left <= left-1'b1;
        if (col+1'b1==width) begin col<=0; row<=row+stride; end
        else col<=col+1'b1;
      end
      if (fetch && !wr) count<=count+1'b1;
      if (!fetch && wr) count<=count-1'b1;
    end
  end
endmodule
