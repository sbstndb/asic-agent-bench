module axis_downsize (
    input clk, reset,
    input [63:0] s_tdata,
    input [7:0] s_tkeep,
    input s_tlast, s_tvalid,
    output s_tready,
    output [31:0] m_tdata,
    output [3:0] m_tkeep,
    output m_tlast, m_tvalid,
    input m_tready
);
    assign s_tready = 1'b1;
    assign m_tdata = 32'd0;
    assign m_tkeep = 4'd0;
    assign m_tlast = 1'b0;
    assign m_tvalid = 1'b0;
endmodule
