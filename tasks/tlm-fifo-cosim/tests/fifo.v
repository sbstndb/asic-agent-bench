module fifo #(
  parameter WIDTH = 8, DEPTH = 3,
  localparam PW = DEPTH > 1 ? $clog2(DEPTH) : 1,
  localparam CW = $clog2(DEPTH+1)
)(
  input clk, reset, in_valid, out_ready,
  input [WIDTH-1:0] in_data,
  output in_ready, out_valid,
  output [WIDTH-1:0] out_data
);
  reg [WIDTH-1:0] mem [0:DEPTH-1];
  reg [PW-1:0] rd, wr;
  reg [CW-1:0] count;
  wire pop = out_valid && out_ready;
  wire push = in_valid && in_ready;
  assign out_valid = count != 0;
  assign in_ready = count < DEPTH || pop;
  assign out_data = mem[rd];
  always @(posedge clk) begin
    if (reset) begin
      rd <= 0;
      wr <= 0;
      count <= 0;
    end else begin
      case ({push,pop})
        2'b10: count <= count + 1'b1;
        2'b01: count <= count - 1'b1;
        default: ;
      endcase
      if (push) begin
        mem[wr] <= in_data;
        wr <= wr == DEPTH-1 ? 0 : wr + 1'b1;
      end
      if (pop) rd <= rd == DEPTH-1 ? 0 : rd + 1'b1;
    end
  end
endmodule
