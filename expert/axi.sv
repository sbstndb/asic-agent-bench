`include "axi/typedef.svh"
// Read traffic development probe. One outstanding request per source.
module probe;
  typedef logic [31:0] addr_t;
  typedef logic [63:0] data_t;
  typedef logic [7:0] strb_t;
  typedef logic [3:0] sid_t;
  typedef logic [6:0] mid_t;
  typedef logic user_t;
  `AXI_TYPEDEF_ALL(s,addr_t,sid_t,data_t,strb_t,user_t)
  `AXI_TYPEDEF_ALL(m,addr_t,mid_t,data_t,strb_t,user_t)
  localparam axi_pkg::xbar_cfg_t Cfg = '{
    NoSlvPorts:8, NoMstPorts:8, MaxMstTrans:8, MaxSlvTrans:8,
    FallThrough:0, LatencyMode:axi_pkg::CUT_ALL_AX, PipelineStages:0,
    AxiIdWidthSlvPorts:4, AxiIdUsedSlvPorts:4, UniqueIds:0,
    AxiAddrWidth:32, AxiDataWidth:64, NoAddrRules:8};
  logic clk=0, rst_n=0;
  always #5 clk=~clk;
  s_req_t [7:0] req;
  s_resp_t [7:0] rsp;
  m_req_t [7:0] out_req;
  m_resp_t [7:0] out_rsp;
  axi_pkg::xbar_rule_32_t [7:0] rules;
  axi_xbar #(.Cfg(Cfg),.ATOPs(0),.rule_t(axi_pkg::xbar_rule_32_t),
    .slv_aw_chan_t(s_aw_chan_t),.mst_aw_chan_t(m_aw_chan_t),.w_chan_t(s_w_chan_t),
    .slv_b_chan_t(s_b_chan_t),.mst_b_chan_t(m_b_chan_t),
    .slv_ar_chan_t(s_ar_chan_t),.mst_ar_chan_t(m_ar_chan_t),
    .slv_r_chan_t(s_r_chan_t),.mst_r_chan_t(m_r_chan_t),
    .slv_req_t(s_req_t),.slv_resp_t(s_resp_t),.mst_req_t(m_req_t),.mst_resp_t(m_resp_t))
    dut(.clk_i(clk),.rst_ni(rst_n),
        .slv_ports_req_i(req),.slv_ports_resp_o(rsp),.mst_ports_req_o(out_req),
        .mst_ports_resp_i(out_rsp),.addr_map_i(rules),
        .en_default_mst_port_i('0),.default_mst_port_i('0));
  `include "mixed.svh"
`ifdef AXI_PILOT
  `include "stream.svh"
  initial begin
    if ($test$plusargs("mixed")) mixed($test$plusargs("moving"));
    else stream();
    $finish;
  end
`else
  int sent[8], done[8], cycle, total;
  bit hot;
  int start[8], hist[5001], cumulative;
  initial begin
    if ($test$plusargs("mixed")) begin
      mixed($test$plusargs("moving"));
      $finish;
    end
    hot=$test$plusargs("hot");
    req='0; out_rsp='0;
    for(int i=0;i<8;i++) begin
      rules[i]='{idx:i,start_addr:i*4096,end_addr:(i+1)*4096};
      out_rsp[i].ar_ready=1;
    end
    repeat(5) @(negedge clk);
    rst_n=1;
    while(total<2048 && cycle<5000) begin
      for(int i=0;i<8;i++) begin
        if(sent[i]==done[i] && sent[i]<256 && !req[i].ar_valid) begin
          start[i]=cycle;
          req[i].ar_valid=1; req[i].ar.id=i[3:0];
          req[i].ar.addr=(hot ? 0 : i*4096) + 8*sent[i];
          req[i].ar.size=3;
        end
        req[i].r_ready=(cycle+3*i)%11 != 0;
      end
      @(posedge clk);
      for(int i=0;i<8;i++) begin
        if(req[i].ar_valid && rsp[i].ar_ready) sent[i]++;
        if(rsp[i].r_valid && req[i].r_ready) begin
          if(done[i]>=sent[i] || rsp[i].r.id!=i[3:0] || !rsp[i].r.last || rsp[i].r.resp!=0 ||
             rsp[i].r.data != ((hot ? 0 : i*4096)+8*done[i])) $fatal(1,"bad reply");
          hist[cycle-start[i]+1]++; done[i]++; total++;
        end
      end
      // Capture handshakes before any DUT state updates.
      begin
        automatic m_req_t [7:0] sampled=out_req;
        automatic s_resp_t [7:0] accepted=rsp;
        @(negedge clk);
        for(int i=0;i<8;i++) begin
          if(accepted[i].ar_ready) req[i].ar_valid=0;
          if(sampled[i].r_ready) out_rsp[i].r_valid=0;
          if(sampled[i].ar_valid && out_rsp[i].ar_ready) begin
            if(sampled[i].ar.addr/4096!=i) $fatal(1,"wrong bank");
            out_rsp[i].r_valid=1; out_rsp[i].r.last=1;
            out_rsp[i].r.id=sampled[i].ar.id;
            out_rsp[i].r.data={32'b0, sampled[i].ar.addr};
          end
          out_rsp[i].ar_ready=!out_rsp[i].r_valid;
        end
      end
      cycle++;
    end
    if(total!=2048) $fatal(1,"timeout");
    for(int i=1;i<=5000;i++) begin
      cumulative+=hist[i];
      if(cumulative*100>=99*total) begin
        $display("AXI hot=%0d responses=%0d cycles=%0d p99=%0d",hot,total,cycle,i);
        break;
      end
    end
    $finish;
  end
`endif
endmodule
