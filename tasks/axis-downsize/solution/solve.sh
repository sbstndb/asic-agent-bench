#!/usr/bin/env bash
set -eu
cd /workspace
cat > axis_downsize.v <<'RTL'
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
    reg [63:0] data;
    reg [7:0] keep;
    reg last, valid, upper;

    assign s_tready = !valid;
    assign m_tvalid = valid;
    assign m_tdata = upper ? data[63:32] : data[31:0];
    assign m_tkeep = upper ? keep[7:4] : keep[3:0];
    assign m_tlast = last && (upper || !(|keep[7:4]));

    always @(posedge clk) begin
        if (reset) begin
            valid <= 1'b0;
        end else if (s_tvalid && s_tready) begin
            data <= s_tdata;
            keep <= s_tkeep;
            last <= s_tlast;
            upper <= !(|s_tkeep[3:0]) && (|s_tkeep[7:4]);
            valid <= (|s_tkeep) || s_tlast;
        end else if (m_tvalid && m_tready) begin
            if (!upper && (|keep[7:4]))
                upper <= 1'b1;
            else
                valid <= 1'b0;
        end
    end
endmodule
RTL
