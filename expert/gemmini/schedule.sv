// Two clients share one weight-stationary mesh. The baseline alternates
// complete jobs and reserves a result slot before issuing an activation.
module schedule #(parameter int N=16) (
  input logic clock, reset,
  input logic [1:0] offer, load, last, result_ready,
  input logic [1:0][8*N-1:0] vector_in,
  output logic [1:0] ready, result_valid,
  output logic [1:0][20*N-1:0] result
);
  localparam int P=$clog2(2*N);
  logic busy, owner, turn, pick;
  logic [1:0][P:0] reserved;
  logic [1:0] issue, pop;
  logic [1:0] take;
  always_comb begin
    pick=busy ? owner : (offer[turn] ? turn : !turn);
    ready='0;
    ready[pick]=load[pick] || reserved[pick]<2*N;
    take=ready & offer;
  end
  wire fire=|take;
  wire is_data=!load[pick];
  wire [8*N-1:0] vec=vector_in[pick];
  assign issue=take & ~load;
  assign pop=result_valid & result_ready;
  always_ff @(posedge clock) begin
    if(reset) begin busy<=0; owner<=0; turn<=0; end
    else if(fire) begin
      busy<=!last[pick];
      owner<=pick;
      turn<=!pick;
    end
  end

  logic [8*N-1:0] a,d;
  logic [N-1:0] valid,prop,available;
  logic [20*N-1:0] y,aligned;
  logic [2*N-2:0] tags,client;
  always_ff @(posedge clock) begin
    if(reset) begin tags<='0; client<='0; end
    else begin
      tags<={tags[2*N-3:0],fire && is_data};
      client<={client[2*N-3:0],pick};
    end
  end
  for(genvar i=0;i<N;i++) begin : align
    logic [9:0] delays[0:i];
    assign delays[0]={fire,is_data,vec[8*i+:8]};
    for(genvar j=0;j<i;j++)
      always_ff @(posedge clock) delays[j+1]<=reset ? '0 : delays[j];
    assign {valid[i],prop[i],a[8*i+:8]}=delays[i];
    assign d[8*i+:8]=a[8*i+:8];
    logic [19:0] sums[0:N-1-i];
    assign sums[0]=y[20*i+:20];
    for(genvar j=0;j<N-1-i;j++)
      always_ff @(posedge clock) sums[j+1]<=reset ? '0 : sums[j];
    assign aligned[20*i+:20]=sums[N-1-i];
  end
  IntMesh mesh(.*);

  for(genvar s=0;s<2;s++) begin : sink
    logic [20*N-1:0] fifo[0:2*N-1];
    logic [P-1:0] rd,wr;
    logic [P:0] count;
    wire push=available[N-1] && tags[2*N-2] && client[2*N-2]==s;
    assign result_valid[s]=count!=0;
    assign result[s]=fifo[rd];
    always_ff @(posedge clock) begin
      if(reset) begin reserved[s]<='0; rd<='0; wr<='0; count<='0; end
      else begin
        if(push) begin fifo[wr]<=aligned; wr<=wr+1'b1; end
        if(pop[s]) rd<=rd+1'b1;
        count<=count+push-pop[s];
        reserved[s]<=reserved[s]+issue[s]-pop[s];
      end
    end
  end
endmodule
