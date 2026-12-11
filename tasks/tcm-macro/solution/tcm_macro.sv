module tcm_macro (
  input clk, reset,
  input [1:0] req, write,
  input [19:0] addr,
  input [63:0] wdata,
  output reg [1:0] ready,
  output reg [1:0] rsp,
  output wire [63:0] rdata
);
  reg [3:0] prefer_one;
  reg [1:0] bank0_response, bank1_response;
  wire [1:0] bank0 = addr[1:0], bank1 = addr[11:10];
  wire collision = (&req) && bank0 == bank1;
  wire [31:0] bank_data [0:3];
  wire [1:0] accept = req & ready;

  always @* begin
    ready = reset ? 0 : req;
    if (!reset && collision)
      ready = prefer_one[bank0] ? 2'b10 : 2'b01;
  end

  for (genvar bank = 0; bank < 4; bank++) begin : banks
    wire select0 = accept[0] && bank0 == bank;
    wire select1 = accept[1] && bank1 == bank;
    fakeram7_256x32 ram (
      .clk(clk),
      .ce_in(select0 || select1),
      .we_in(select1 ? write[1] : write[0]),
      .addr_in(select1 ? addr[19:12] : addr[9:2]),
      .wd_in(select1 ? wdata[63:32] : wdata[31:0]),
      .rd_out(bank_data[bank])
    );
  end

  assign rdata = {bank_data[bank1_response], bank_data[bank0_response]};

  always @(posedge clk) begin
    if (reset) begin
      prefer_one <= 0;
      rsp <= 0;
      bank0_response <= 0;
      bank1_response <= 0;
    end else begin
      if (collision) prefer_one[bank0] <= accept[0];
      rsp <= accept & ~write;
      if (accept[0]) bank0_response <= bank0;
      if (accept[1]) bank1_response <= bank1;
    end
  end
endmodule
