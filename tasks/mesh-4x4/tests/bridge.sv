module bridge;
  reg clk=0, reset;
  reg [15:0] inject, sink;
  reg [639:0] payload;
  wire [79:0] iv, ir, ov, ordy;
  wire [3199:0] idata, odata;
  for (genvar n=0; n<16; n=n+1) begin: tile
    router dut(.clk(clk), .reset(reset), .node(n[3:0]),
      .in_valid(iv[5*n+:5]), .in_ready(ir[5*n+:5]), .in_flit(idata[200*n+:200]),
      .out_valid(ov[5*n+:5]), .out_ready(ordy[5*n+:5]), .out_flit(odata[200*n+:200]));
    assign iv[5*n]=inject[n];
    assign idata[200*n+:40]=payload[40*n+:40];
    assign ordy[5*n]=sink[n];
    for (genvar p=1;p<5;p=p+1) begin: link
      localparam integer i=5*n+p;
      localparam integer x=n%4, y=n/4;
      if ((p==1 && y==0)||(p==2 && x==3)||(p==3 && y==3)||(p==4 && x==0)) begin
        assign iv[i]=0;
        assign idata[40*i+:40]=0;
        assign ordy[i]=0;
      end else begin
        localparam integer peer=n+(p==1?-4:p==2?1:p==3?4:-1);
        localparam integer j=5*peer+(p==1?3:p==2?4:p==3?1:2);
        assign iv[i]=ov[j];
        assign idata[40*i+:40]=odata[40*j+:40];
        assign ordy[i]=ir[j];
      end
    end
  end
  initial forever begin
    if ($fscanf(32'h80000000,"%h %h %h %h",reset,inject,payload,sink)!=4) $finish;
    #5;
    $display("%b %b %b %b",ir,ov,ordy,odata);
    $fflush();
    #1 clk=1; #4 clk=0;
  end
endmodule
