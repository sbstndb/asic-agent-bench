#!/usr/bin/env bash
set -eu
cd /workspace
cat > axi_write_downsize.sv <<'RTL'
module axi_write_downsize (
  input clk, reset,
  input s_awvalid, output s_awready,
  input [31:0] s_awaddr, input [7:0] s_awlen, input [3:0] s_awid,
  input s_wvalid, output s_wready,
  input [63:0] s_wdata, input [7:0] s_wstrb, input s_wlast,
  output s_bvalid, input s_bready, output [1:0] s_bresp, output [3:0] s_bid,
  output m_awvalid, input m_awready,
  output reg [31:0] m_awaddr, output reg [7:0] m_awlen,
  output m_wvalid, input m_wready,
  output [31:0] m_wdata, output [3:0] m_wstrb, output m_wlast,
  input m_bvalid, output m_bready, input [1:0] m_bresp
);
  reg active, address_pending, pending, high_half, saved_last, data_done, response;
  reg [63:0] saved_data;
  reg [7:0] saved_strb;
  reg [3:0] saved_id;
  reg [1:0] saved_response;

  assign s_awready = !reset && !active;
  assign s_wready = !reset && active && !pending && !data_done;
  assign m_awvalid = !reset && address_pending;
  assign m_wvalid = !reset && pending;
  assign m_wdata = high_half ? saved_data[63:32] : saved_data[31:0];
  assign m_wstrb = high_half ? saved_strb[7:4] : saved_strb[3:0];
  assign m_wlast = high_half && saved_last;
  assign m_bready = !reset && active && data_done && !address_pending && !response;
  assign s_bvalid = !reset && response;
  assign s_bresp = saved_response;
  assign s_bid = saved_id;

  always @(posedge clk) begin
    if (reset) begin
      active <= 0;
      address_pending <= 0;
      pending <= 0;
      high_half <= 0;
      data_done <= 0;
      response <= 0;
    end else begin
      if (s_awvalid && s_awready) begin
        active <= 1;
        address_pending <= 1;
        m_awaddr <= s_awaddr;
        m_awlen <= {s_awlen[6:0],1'b1};
        saved_id <= s_awid;
        data_done <= 0;
      end
      if (m_awvalid && m_awready) address_pending <= 0;
      if (s_wvalid && s_wready) begin
        saved_data <= s_wdata;
        saved_strb <= s_wstrb;
        saved_last <= s_wlast;
        high_half <= 0;
        pending <= 1;
      end
      if (m_wvalid && m_wready) begin
        if (high_half) begin
          pending <= 0;
          if (saved_last) data_done <= 1;
        end else high_half <= 1;
      end
      if (m_bvalid && m_bready) begin
        saved_response <= m_bresp;
        response <= 1;
      end
      if (s_bvalid && s_bready) begin
        response <= 0;
        active <= 0;
      end
    end
  end
endmodule
RTL
