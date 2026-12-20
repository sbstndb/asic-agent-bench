// Four single-beat readers and four four-beat INCR writers.
// Each target has independent read and write service, with bounded stalls.
task automatic mixed(input bit moving);
  int issued[8], received[8], first[8], srcbeat[8], dstbeat[8], bank[8];
  int hist[2][20001], acc, cycle, total, beats;
  int phase;
  int reads[8], writes[8];
  bit writing[8];
  m_aw_chan_t dest[8];
  m_req_t [7:0] snapshot;
  s_resp_t [7:0] accepted;
  phase=0;
  if($value$plusargs("phase=%d",phase) && phase<0) $fatal(1,"invalid phase");
  req='0; out_rsp='0; total=0; cycle=0; beats=0;
  for(int i=0;i<8;i++) begin
    rules[i]='{idx:i,start_addr:i*4096,end_addr:(i+1)*4096};
    reads[i]=0; writes[i]=0; issued[i]=0; received[i]=0; writing[i]=0; srcbeat[i]=0;
  end
  repeat(5) @(negedge clk);
  rst_n=1;
  while(total<1024 && cycle<20000) begin
    for(int i=0;i<8;i++) begin
      if(issued[i]==received[i] && issued[i]<128) begin
        first[i]=cycle;
        // The offered trace is invariant to DUT speed.
        bank[i]=moving ? (issued[i]/16)%8 : i%4;
        if(i<4) begin
          req[i].ar_valid=1; req[i].ar.id=i[3:0]; req[i].ar.size=3;
          req[i].ar.addr=bank[i]*4096+issued[i]*8;
        end else begin
          req[i].aw_valid=1; req[i].aw.id=i[3:0];
          req[i].aw.size=3; req[i].aw.len=3; req[i].aw.burst=1;
          req[i].aw.addr=bank[i]*4096+32*(issued[i]%128);
          req[i].w_valid=1; req[i].w.strb='1; srcbeat[i]=0;
        end
        issued[i]++;
      end
      req[i].r_ready=(cycle+i+phase)%9>=2;
      req[i].b_ready=(cycle+i+phase)%13>=3;
      req[i].w.data={i[7:0],21'b0,req[i].aw.addr,srcbeat[i][2:0]};
      req[i].w.last=srcbeat[i]==3;
      out_rsp[i].ar_ready=!out_rsp[i].r_valid && (cycle+i+phase)%7!=2;
      out_rsp[i].aw_ready=!writing[i] && !out_rsp[i].b_valid && (cycle+i+phase)%5!=1;
      out_rsp[i].w_ready=writing[i] && (cycle+i+phase)%11>=3;
    end
    @(posedge clk);
    snapshot=out_req; accepted=rsp;
    @(negedge clk);
    for(int i=0;i<8;i++) begin
      if(accepted[i].aw_ready) req[i].aw_valid=0;
      if(accepted[i].ar_ready) req[i].ar_valid=0;
      if(accepted[i].w_ready && req[i].w_valid) begin
        srcbeat[i]++;
        if(srcbeat[i]==4) req[i].w_valid=0;
      end
      if(accepted[i].r_valid && req[i].r_ready) begin
        if(i>=4 || issued[i]<=received[i] || req[i].ar_valid ||
           accepted[i].r.id!=i[3:0] || !accepted[i].r.last || accepted[i].r.resp!=0 ||
           accepted[i].r.data!={32'b0,req[i].ar.addr}) $fatal(1,"bad read");
        hist[0][cycle-first[i]+1]++; received[i]++; total++;
      end
      if(accepted[i].b_valid && req[i].b_ready) begin
        if(i<4 || issued[i]<=received[i] || req[i].aw_valid || srcbeat[i]!=4 ||
           accepted[i].b.id!=i[3:0] || accepted[i].b.resp!=0) $fatal(1,"bad write response");
        hist[1][cycle-first[i]+1]++; received[i]++; total++;
      end
      if(snapshot[i].r_ready) out_rsp[i].r_valid=0;
      if(snapshot[i].b_ready) out_rsp[i].b_valid=0;
      if(snapshot[i].ar_valid && out_rsp[i].ar_ready) begin
        int src;
        src=int'(snapshot[i].ar.id[3:0]);
        if(src>=4 || reads[src]>=128 || snapshot[i].ar.addr!=
            (moving ? reads[src]/16 : src)*4096+8*reads[src]) $fatal(1,"read trace");
        reads[src]++;
        if(snapshot[i].ar.addr/4096!=i || snapshot[i].ar.len!=0 || snapshot[i].ar.size!=3)
          $fatal(1,"bad AR");
        out_rsp[i].r_valid=1; out_rsp[i].r.last=1;
        out_rsp[i].r.id=snapshot[i].ar.id;
        out_rsp[i].r.data={32'b0,snapshot[i].ar.addr};
      end
      if(snapshot[i].aw_valid && out_rsp[i].aw_ready) begin
        int src;
        src=int'(snapshot[i].aw.id[3:0]);
        if(src<4 || src>=8 || writes[src]>=128 || snapshot[i].aw.addr!=
            (moving ? writes[src]/16 : src%4)*4096+32*writes[src]) $fatal(1,"write trace");
        writes[src]++;
        dest[i]=snapshot[i].aw; dstbeat[i]=0; writing[i]=1;
        if(dest[i].addr/4096!=i || dest[i].len!=3 || dest[i].size!=3 || dest[i].burst!=1)
          $fatal(1,"bad AW");
      end
      if(snapshot[i].w_valid && out_rsp[i].w_ready) begin
        if(!writing[i] || snapshot[i].w.strb!='1 || snapshot[i].w.last!=(dstbeat[i]==3) ||
           snapshot[i].w.data!={4'b0,dest[i].id[3:0],21'b0,dest[i].addr,dstbeat[i][2:0]})
          $fatal(1,"bad write data or ordering");
        dstbeat[i]++; beats++;
        if(dstbeat[i]==4) begin
          writing[i]=0; out_rsp[i].b_valid=1; out_rsp[i].b.id=dest[i].id;
        end
      end
    end
    cycle++;
  end
  if(total!=1024 || beats!=2048) $fatal(1,"mixed traffic did not drain");
  for(int i=0;i<8;i++) begin
    if(received[i]!=128 || reads[i]+writes[i]!=128 || writing[i]) $fatal(1,"source drain");
  end
  for(int k=0;k<2;k++) begin
    acc=0;
    for(int l=1;l<=20000;l++) begin
      acc+=hist[k][l];
      if(acc*100>=99*512) begin
        $display("AXI moving=%0d write=%0d responses=512 cycles=%0d p99=%0d",moving,k,cycle,l);
        break;
      end
    end
  end
endtask
