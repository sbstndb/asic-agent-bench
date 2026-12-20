// Baseline controller for a stream of independent weight-stationary tiles.
// One shared input vector per cycle. The output sink is always ready.
module schedule #(parameter int N=16) (
  input logic clock, reset, offer, load, last,
  input logic [8*N-1:0] vector_in,
  output logic ready, result_valid,
  output logic [20*N-1:0] result
);
  logic [8*N-1:0] a,d;
  logic [N-1:0] valid,prop,available;
  logic [20*N-1:0] y;
  logic [2*N-2:0] tags;
  logic closing;
  wire fire=offer && ready;
  assign ready=!closing;
  always_ff @(posedge clock) begin
    if(reset) begin tags<='0; closing<=0; end
    else begin
      tags<={tags[2*N-3:0],fire && !load};
      if(fire && last) closing<=1;
      else if(closing && tags=='0) closing<=0;
    end
  end
  for(genvar i=0;i<N;i++) begin : align
    logic [9:0] delays[0:i];
    assign delays[0]={fire,!load,vector_in[8*i+:8]};
    for(genvar j=0;j<i;j++)
      always_ff @(posedge clock) delays[j+1]<=reset ? '0 : delays[j];
    assign {valid[i],prop[i],a[8*i+:8]}=delays[i];
    assign d[8*i+:8]=a[8*i+:8];
    logic [19:0] sums[0:N-1-i];
    assign sums[0]=y[20*i+:20];
    for(genvar j=0;j<N-1-i;j++)
      always_ff @(posedge clock) sums[j+1]<=sums[j];
    assign result[20*i+:20]=sums[N-1-i];
  end
  assign result_valid=available[N-1] && tags[2*N-2];
  IntMesh mesh(.*);
endmodule
