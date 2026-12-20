module tb;
  localparam int N = `DIM;
  bit clock, reset;
  always #5 clock = !clock;
  logic [8*N-1:0] a,d;
  logic [N-1:0] valid,prop,available;
  logic [20*N-1:0] y;
  IntMesh dut(.*);
  int batch, seed, ncols, depth, checks, steps;
  function automatic int activation(int m,int k);
    return ((seed+13*m+47*k+7*m*k)%256)-128;
  endfunction
  function automatic int weight(int k,int c);
    return ((seed*3+71*k+9*c+11*k*c)%256)-128;
  endfunction
  initial begin
    if(!$value$plusargs("seed=%d",seed)) $fatal(1,"seed");
    for(int profile=0;profile<8;profile++) begin
      batch=1<<profile;
      if(profile==7) batch=3;
      depth=profile==7 ? N-1 : N;
      ncols=profile==7 ? N-2 : N;
      a=0; d=0; valid=0; prop=0; reset=1; checks=0;
      repeat(2*N) @(negedge clock);
      reset=0;
      // Column c sees the wave c cycles later. Reverse the preload along K.
      steps=3*N+batch-2;
      for(int t=0;t<steps+N;t++) begin
        a=0; d=0; valid=0; prop=0;
        for(int i=0;i<N;i++) begin
          int u,m;
          u=t-i;
          m=u-N;
          valid[i]=u>=0 && u<N+batch;
          prop[i]=u>=N;
          if(u>=0 && u<N && N-1-u<depth && i<ncols)
            d[8*i+:8]=8'(weight(N-1-u,i));
          if(m>=0 && m<batch && i<depth)
            a[8*i+:8]=8'(activation(m,i));
        end
        @(negedge clock);
        for(int c=0;c<N;c++) begin
          int row, expected;
          row=t-(2*N-1)-c;
          if(available[c] !== (row>=-N && row<batch)) $fatal(1,"valid at t=%d c=%d",t,c);
          if(row>=0 && row<batch) begin
            expected=0;
            if(c<ncols) for(int k=0;k<depth;k++) expected+=activation(row,k)*weight(k,c);
            if(y[20*c+:20]!==20'(expected)) $fatal(1,"m=%d c=%d got %d expected %d",row,c,$signed(y[20*c+:20]),expected);
            checks++;
          end
        end
      end
      if(checks!=batch*N) $fatal(1,"missing output");
      $display("MESH n=%0d batch=%0d k=%0d cols=%0d cycles=%0d useful=%0d",N,batch,depth,ncols,steps,batch*depth*ncols);
    end
    $finish;
  end
endmodule
