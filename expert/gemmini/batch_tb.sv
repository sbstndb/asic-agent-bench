module tb;
  localparam int N=`DIM;
  localparam int JOBS=12;
  bit clock,reset;
  always #5 clock=!clock;
  logic [1:0] offer,load,last,ready,result_valid,result_ready;
  logic [1:0][8*N-1:0] vector_in;
  logic [1:0][20*N-1:0] result,held;
  schedule #(.N(N)) dut(.*);
  int seed,cycles,stalls,useful,completed;
  int job[2],u[2],sent[2],received[2],gap[2],worst_wait[2];
  logic [1:0] take,blocked;
  logic [20*N-1:0] expect_row[2][JOBS*64];

  // Stateless mixing makes values independent of the candidate's cycle count.
  function automatic int unsigned mix(input int unsigned x);
    x=(x^(x>>16))*32'h7feb352d;
    x=(x^(x>>15))*32'h846ca68b;
    return x^(x>>16);
  endfunction
  function automatic int height(int p,int s,int j);
    if(p<7) return 1<<p;
    if(p==7) return 3;
    return 1+int'(mix(seed+s*737+j*13)%16);
  endfunction
  function automatic int elem(int s,int j,int r,int c,bit wt);
    return int'(mix(seed+104729*s+4099*j+64*r+c+wt*32'h51400)%256)-128;
  endfunction
  task automatic exercise(input int p, input bit flush);
    int m[2],depth,cols;
    int packets;
    reset=1; offer=0; result_ready=0; blocked=0;
    repeat(4) @(negedge clock);
    reset=0; cycles=0; stalls=0; useful=0; completed=0; packets=0;
    depth=p==7 ? N-1 : N; cols=p==7 ? N-2 : N;
    for(int s=0;s<2;s++) begin
      job[s]=0; u[s]=0; sent[s]=0; received[s]=0; gap[s]=0; worst_wait[s]=0;
    end
    while((completed<2*JOBS || received[0]!=sent[0] || received[1]!=sent[1]) && cycles<10000) begin
      for(int s=0;s<2;s++) begin
        m[s]=height(p,s,job[s]);
        if(gap[s]>0) gap[s]--;
        else if(job[s]<JOBS) offer[s]=1;
        load[s]=u[s]<N;
        last[s]=u[s]==N+m[s]-1;
        vector_in[s]=0;
        for(int i=0;i<N;i++) begin
          if(load[s] && N-1-u[s]<depth && i<cols)
            vector_in[s][8*i+:8]=8'(elem(s,job[s],N-1-u[s],i,1));
          if(!load[s] && i<depth)
            vector_in[s][8*i+:8]=8'(elem(s,job[s],u[s]-N,i,0));
        end
        if(!offer[s]) begin
          load[s]=cycles[0]; last[s]=cycles[1]; vector_in[s]={N{8'(cycles+seed+s)}};
        end
        result_ready[s]=p==5 || p==6 || (mix(seed+cycles+2141*s)%7>=2 &&
          (cycles+seed+47*s)%113>=23);
        if(flush) result_ready[s]=0;
      end
      @(posedge clock);
      take=offer & ready;
      for(int s=0;s<2;s++) begin
        if(offer[s] && !ready[s]) begin
          stalls++; worst_wait[s]++;
          if(worst_wait[s]>1024) $fatal(1,"client starvation");
        end else worst_wait[s]=0;
        if(take[s]) packets++;
        if(take[s] && !load[s]) begin
          for(int c=0;c<N;c++) begin
            int v;
            v=0;
            if(c<cols) for(int k=0;k<depth;k++)
              v+=elem(s,job[s],u[s]-N,k,0)*elem(s,job[s],k,c,1);
            expect_row[s][sent[s]][20*c+:20]=20'(v);
          end
          sent[s]++; useful+=depth*cols;
        end
        if(blocked[s] && (!result_valid[s] || result[s]!==held[s])) $fatal(1,"unstable stalled output");
        if(result_valid[s]) begin
          if(received[s]>=sent[s]) $fatal(1,"early or duplicate result");
          if(result[s]!==expect_row[s][received[s]]) $fatal(1,"GEMM p=%0d client=%0d row=%0d",p,s,received[s]);
          if(result_ready[s]) received[s]++;
        end
        blocked[s]=result_valid[s] && !result_ready[s];
        held[s]=result[s];
      end
      @(negedge clock);
      for(int s=0;s<2;s++) if(take[s]) begin
        if(p!=5 && p!=6 && mix(seed+job[s]*257+u[s]+s*1741)%5==0)
          gap[s]=1+int'(mix(seed+u[s]+31*job[s]+s*819)%5);
        if(last[s]) begin job[s]++; u[s]=0; completed++; end
        else u[s]++;
        offer[s]=0;
      end
      cycles++;
      if(flush && cycles==6*N+30) return;
    end
    if(completed!=2*JOBS || received[0]!=sent[0] || received[1]!=sent[1])
      $fatal(1,"incomplete jobs");
    offer=0; result_ready='1;
    repeat(4*N) begin @(posedge clock); if(|result_valid) $fatal(1,"extra result"); @(negedge clock); end
    $display("BATCH n=%0d profile=%0d batch=%0d jobs=%0d cycles=%0d useful=%0d input_stalls=%0d packets=%0d",N,p,p==8?0:height(p,0,0),completed,cycles,useful,stalls,packets);
  endtask
  initial begin
    if(!$value$plusargs("seed=%d",seed)) $fatal(1,"seed");
    exercise(0,1);
    for(int p=0;p<9;p++) exercise(p,0);
    $finish;
  end
endmodule
