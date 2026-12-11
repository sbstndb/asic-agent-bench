module tb;
  reg clk=0, reset=1;
  reg s_awvalid=0, s_wvalid=0, s_bready=0, m_awready=0, m_wready=0, m_bvalid=0;
  reg [31:0] s_awaddr;
  reg [7:0] s_awlen;
  reg [3:0] s_awid;
  reg [63:0] s_wdata;
  reg [7:0] s_wstrb;
  reg s_wlast;
  reg [1:0] m_bresp;
  wire s_awready,s_wready,s_bvalid,m_awvalid,m_wvalid,m_wlast,m_bready;
  wire [1:0] s_bresp;
  wire [3:0] s_bid,m_wstrb;
  wire [31:0] m_awaddr,m_wdata;
  wire [7:0] m_awlen;
  integer t,i,n,cycle,received,address_count,sent;
  reg [31:0] address_expected;
  reg [3:0] id_expected;
  reg [1:0] response_expected;
  reg [63:0] data_expected[0:127];
  reg [7:0] strb_expected[0:127];
  reg aw_stalled=0,w_stalled=0,b_stalled=0,done,aw_sent,b_sent;
  reg [39:0] aw_saved;
  reg [36:0] w_saved;
  reg [5:0] b_saved;
  axi_write_downsize dut(.*);
  always #5 clk=~clk;

  initial begin
    @(negedge clk); reset=0;
    s_awvalid=1; s_awaddr=32'h1000; s_awlen=0; s_awid=7;
    @(posedge clk);
    while (!s_awready) @(posedge clk);
    @(negedge clk); s_awvalid=0;
    s_wvalid=1; s_wdata=64'h123456789abcdef0; s_wstrb=8'hff; s_wlast=1;
    @(posedge clk);
    while (!s_wready) @(posedge clk);
    @(negedge clk); s_wvalid=0; reset=1;
    @(posedge clk); #1;
    if (m_awvalid || m_wvalid || s_bvalid) $fatal(1,"reset left an outstanding transfer");
    @(negedge clk); reset=0;
    if (m_awvalid || m_wvalid || s_bvalid) $fatal(1,"stale transfer survived reset");
    for (t=0;t<27;t=t+1) begin
      n=(t==26) ? 128 : 1+t%11;
      address_expected=32'h2000+t*4096;
      id_expected=t^9;
      response_expected=t%3==0 ? 0 : (t%3==1 ? 2 : 3);
      for (i=0;i<n;i=i+1) begin
        data_expected[i][63:32]=32'h89385712^(i*3571);
        data_expected[i][31:0]=32'h26748abd^(t*911+i);
        strb_expected[i]=(t*147+i*53);
      end
      received=0; address_count=0; sent=0; cycle=0; done=0; aw_sent=0; b_sent=0; m_bvalid=0;
      while (!done) begin
        s_awvalid=(!aw_sent && cycle>=t%3);
        s_awaddr=address_expected; s_awlen=n-1; s_awid=id_expected;
        s_wvalid=sent<n;
        s_wdata=data_expected[sent]; s_wstrb=strb_expected[sent]; s_wlast=sent==n-1;
        m_awready=cycle>=14 && cycle%7!=2 && (t!=0 || received>0);
        m_wready=cycle%9>=4;
        if (b_sent) m_bvalid=0;
        else if (address_count==1 && received==2*n && cycle%5==1) m_bvalid=1;
        m_bresp=response_expected;
        s_bready=cycle%11>=7;
        @(posedge clk);
        if (aw_stalled && (!m_awvalid || {m_awaddr,m_awlen} !== aw_saved))
          $fatal(1,"AW changed under stall");
        if (w_stalled && (!m_wvalid || {m_wdata,m_wstrb,m_wlast} !== w_saved))
          $fatal(1,"W changed under stall");
        if (b_stalled && (!s_bvalid || {s_bid,s_bresp} !== b_saved))
          $fatal(1,"B changed under stall");
        aw_stalled=m_awvalid&&!m_awready; aw_saved={m_awaddr,m_awlen};
        w_stalled=m_wvalid&&!m_wready; w_saved={m_wdata,m_wstrb,m_wlast};
        b_stalled=s_bvalid&&!s_bready; b_saved={s_bid,s_bresp};
        if (s_awvalid && s_awready) aw_sent=1;
        if (m_bvalid && m_bready) b_sent=1;
        if (s_wvalid && s_wready) sent=sent+1;
        if (m_awvalid && m_awready) begin
          if (address_count || m_awaddr !== address_expected || m_awlen !== (2*n-1))
            $fatal(1,"bad converted address");
          address_count=address_count+1;
        end
        if (m_wvalid && m_wready) begin
          if (received>=2*n ||
             m_wdata !== data_expected[received/2][(received%2)*32+:32] ||
             m_wstrb !== strb_expected[received/2][(received%2)*4+:4] ||
             m_wlast !== (received==2*n-1))
            $fatal(1,"bad output beat %0d in burst %0d",received,t);
          received=received+1;
        end
        if (s_bvalid && s_bready) begin
          if (address_count!=1 || received!=2*n || sent!=n ||
              s_bresp !== response_expected || s_bid !== id_expected)
            $fatal(1,"bad completion");
          done=1;
        end
        @(negedge clk); cycle=cycle+1;
        if (cycle>1800) $fatal(1,"burst timeout");
      end
    end
    $finish;
  end
endmodule
