// Eight sources reuse the same local ID. Per-source responses must remain ordered.
function automatic int address_for(int src, int seq, int mode, int seed);
  int bank;
  case(mode)
    0: bank=(src+seed)%8;
    1: bank=seed%8;
    2: bank=(seq/16+seed)%8;
    default: bank=(seq*5+src+seed+seq/7)%8;
  endcase
  return bank*4096 + 8*seq + 1024*(src%4);
endfunction

function automatic logic [63:0] reply(int addr, int seed, int src);
  return {addr ^ (seed*32'h27d4eb2d), addr ^ (src*32'h13579bdf)};
endfunction

task automatic stream();
  int mode, seed, load, cycle, total, services, hist[30001], first[8][128];
  int sent[8], received[8], seen[8], head[8], tail[8], share[8], lo, hi, acc;
  int quiet, next_offer[8];
  logic [31:0] state;
  logic [63:0] payload[8][8];
  mid_t ids[8][8];
  bit blocked[8], held[8];
  m_ar_chan_t prior_ar[8];
  s_r_chan_t prior_r[8];
  m_req_t [7:0] sample;
  s_resp_t [7:0] accepted;
  if(!$value$plusargs("mode=%d",mode) || !$value$plusargs("seed=%d",seed) ||
     !$value$plusargs("load=%d",load)) $fatal(1,"missing profile");
  state=seed; cycle=0; total=0; services=0; quiet=0;
  req='0; out_rsp='0;
  for(int i=0;i<8;i++) begin
    rules[i]='{idx:i,start_addr:i*4096,end_addr:(i+1)*4096};
    sent[i]=0; received[i]=0; seen[i]=0; head[i]=0; tail[i]=0;
    blocked[i]=0; held[i]=0; share[i]=0; next_offer[i]=0;
  end
  repeat(5) @(negedge clk);
  rst_n=1;
  while(quiet<24 && cycle<30000) begin
    for(int i=0;i<8;i++) begin
      state=state^(state<<13); state=state^(state>>17); state=state^(state<<5);
      if(!req[i].ar_valid && sent[i]<128 && sent[i]-received[i]<8 && cycle>=next_offer[i]) begin
        first[i][sent[i]]=cycle;
        req[i].ar_valid=1; req[i].ar.id=seed[3:0]; req[i].ar.size=3;
        req[i].ar.addr=address_for(i,sent[i],mode,seed);
      end
      req[i].r_ready=mode<2 || state[2:0]>=2;
      out_rsp[i].ar_ready=tail[i]-head[i]<8 && (mode<2 || state[5:3]>=2);
      out_rsp[i].r_valid=head[i]<tail[i];
      out_rsp[i].r.last=1;
      out_rsp[i].r.data=payload[i][head[i]%8];
      out_rsp[i].r.id=ids[i][head[i]%8];
    end
    @(posedge clk);
    sample=out_req; accepted=rsp;
    @(negedge clk);
    if(total==1024) quiet++;
    for(int i=0;i<8;i++) begin
      if(accepted[i].aw_ready && req[i].aw_valid || accepted[i].b_valid ||
         sample[i].aw_valid || sample[i].w_valid) $fatal(1,"unexpected write");
      if(blocked[i] && (!sample[i].ar_valid || sample[i].ar!=prior_ar[i])) $fatal(1,"unstable AR");
      if(held[i] && (!accepted[i].r_valid || accepted[i].r!=prior_r[i])) $fatal(1,"unstable R");
      blocked[i]=sample[i].ar_valid && !out_rsp[i].ar_ready;
      held[i]=accepted[i].r_valid && !req[i].r_ready;
      prior_ar[i]=sample[i].ar; prior_r[i]=accepted[i].r;
      if(req[i].ar_valid && accepted[i].ar_ready) begin
        req[i].ar_valid=0; sent[i]++;
        next_offer[i]=(sent[i]*100)/load;
      end
    end
    for(int i=0;i<8;i++) begin
      if(out_rsp[i].r_valid && sample[i].r_ready) head[i]++;
      if(sample[i].ar_valid && out_rsp[i].ar_ready) begin
        int src, addr;
        src=int'(sample[i].ar.id[6:4]); addr=sample[i].ar.addr;
        if(seen[src]>=sent[src] || addr/4096!=i || addr!=address_for(src,seen[src],mode,seed) ||
           sample[i].ar.id[3:0]!=seed[3:0] || sample[i].ar.len!=0 || sample[i].ar.size!=3)
          $fatal(1,"bad request routing, ID or ordering");
        if(services<512) share[src]++;
        services++; seen[src]++;
        payload[i][tail[i]%8]=reply(addr,seed,src);
        ids[i][tail[i]%8]=sample[i].ar.id; tail[i]++;
      end
      if(accepted[i].r_valid && req[i].r_ready) begin
        if(received[i]>=seen[i] || accepted[i].r.id!=seed[3:0] ||
           !accepted[i].r.last || accepted[i].r.resp!=0 ||
           accepted[i].r.data!=reply(address_for(i,received[i],mode,seed),seed,i))
          $fatal(1,"bad read response");
        hist[cycle-first[i][received[i]]+1]++; received[i]++; total++;
      end
    end
    cycle++;
  end
  if(quiet!=24 || services!=1024) $fatal(1,"failed to drain");
  lo=512; hi=0; acc=0;
  for(int i=0;i<8;i++) begin
    if(sent[i]!=128 || received[i]!=128 || head[i]!=tail[i] || held[i] || blocked[i])
      $fatal(1,"incomplete source");
    if(share[i]<lo) lo=share[i];
    if(share[i]>hi) hi=share[i];
  end
  if(mode==1 && load==100 && 100*lo<95*hi) $fatal(1,"unfair service");
  for(int i=1;i<=30000;i++) begin
    acc+=hist[i];
    if(acc*100>=99*1024) begin
      $display("STREAM mode=%0d load=%0d cycles=%0d p99=%0d min=%0d max=%0d",mode,load,cycle-quiet,i,lo,hi);
      break;
    end
  end
endtask
