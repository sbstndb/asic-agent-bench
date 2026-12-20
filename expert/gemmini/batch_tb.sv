module tb;
  localparam int N=`DIM;
  bit clock,reset;
  always #5 clock=!clock;
  logic offer,load,last,ready,result_valid;
  logic [8*N-1:0] vector_in;
  logic [20*N-1:0] result;
  schedule #(.N(N)) dut(.*);
  int seed, batch, depth, cols, tx, rx, cycles, jobs, stalls;
  bit take;
  function automatic int activation(int job,int m,int k);
    return ((seed+job*53+13*m+47*k+7*m*k)%256)-128;
  endfunction
  function automatic int weight(int job,int k,int c);
    return ((seed*3+job*37+71*k+9*c+11*k*c)%256)-128;
  endfunction
  initial begin
    if(!$value$plusargs("seed=%d",seed)) $fatal(1,"seed");
    for(int p=0;p<9;p++) begin
      batch=p>=7 ? 3 : 1<<p; jobs=8;
      depth=p==7 ? N-1 : N; cols=p==7 ? N-2 : N;
      tx=0; rx=0; cycles=0; stalls=0; offer=0; reset=1;
      repeat(3*N) @(negedge clock);
      reset=0;
      while(rx<batch*jobs && cycles<10000) begin
        int job,u;
        job=tx/(N+batch); u=tx%(N+batch);
        if(!offer && job<jobs && (p!=8 || (cycles+seed)%9>2)) offer=1;
        load=u<N; last=u==N+batch-1;
        vector_in=0;
        for(int i=0;i<N;i++) begin
          if(load && N-1-u<depth && i<cols) vector_in[8*i+:8]=8'(weight(job,N-1-u,i));
          if(!load && i<depth) vector_in[8*i+:8]=8'(activation(job,u-N,i));
        end
        @(posedge clock);
        take=offer && ready;
        if(offer && !ready) stalls++;
        if(result_valid) begin
          for(int c=0;c<N;c++) begin
            int v;
            v=0;
            if(c<cols) for(int k=0;k<depth;k++) v+=activation(rx/batch,rx%batch,k)*weight(rx/batch,k,c);
            if(result[20*c+:20]!==20'(v)) $fatal(1,"GEMM p=%d row=%d col=%d got=%d want=%d",p,rx,c,$signed(result[20*c+:20]),v);
          end
          rx++;
        end
        @(negedge clock);
        if(take) begin tx++; offer=0; end
        cycles++;
      end
      if(tx!=jobs*(N+batch) || rx!=batch*jobs) $fatal(1,"incomplete jobs");
      repeat(3*N) begin @(posedge clock); if(result_valid) $fatal(1,"extra result"); @(negedge clock); end
      $display("BATCH n=%0d profile=%0d batch=%0d jobs=%0d cycles=%0d useful=%0d input_stalls=%0d",N,p,batch,jobs,cycles,jobs*batch*depth*cols,stalls);
    end
    $finish;
  end
endmodule
