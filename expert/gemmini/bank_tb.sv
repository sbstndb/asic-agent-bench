// Four clients. A client waits for its read response before issuing again.
// The reference arbiter is a benchmark adapter, separate from upstream ScratchpadBank.
module tb;
  bit clock,reset;
  always #5 clock=!clock;
  logic [3:0] offer,write,ready,take,valid,wr_ready,rd_ready,consume,select_bank;
  logic [3:0][13:0] address;
  logic [3:0][127:0] wdata,rdata;
  logic [3:0][15:0] mask;
  logic [3:0][1:0] owner,rr;
  logic [3:0][11:0] tag;
  logic [3:0] from_dma,read_a,read_d;
  `include "mapping.svh"
  logic [3:0][13:0] physical;
  always_comb begin
    for(int s=0;s<4;s++) physical[s]=map_addr(address[s]);
    select_bank=0; owner=0; ready=0;
    for(int b=0;b<4;b++) begin
      for(int j=0;j<4;j++) begin
        int s;
        s=(int'(rr[b])+j)%4;
        if(!select_bank[b] && offer[s] && physical[s][1:0]==2'(b)) begin
          select_bank[b]=1;
          owner[b]=s[1:0];
          ready[s]=write[s] ? wr_ready[b] : rd_ready[b];
        end
      end
    end
  end
  for(genvar b=0;b<4;b++) begin : banks
    wire [1:0] who=owner[b];
    wire [15:0] enables=mask[who];
    wire rd=select_bank[b] && !write[who];
    wire wr=select_bank[b] && write[who];
    always_ff @(posedge clock)
      if(reset) rr[b]<=0;
      else if((rd && rd_ready[b]) || (wr && wr_ready[b])) rr[b]<=who+1;
    ScratchpadBank bank(.clock,.reset,
      .io_read_req_valid(rd),.io_read_req_ready(rd_ready[b]),
      .io_read_req_bits_addr(physical[who][13:2]),
      .io_read_req_bits_fromDMA(who[0]),.io_read_req_bits_read_a(who[1]),
      .io_read_req_bits_read_d(^who),.io_read_req_bits_lut_halves({address[who][11:2],who}),
      .io_read_resp_valid(valid[b]),.io_read_resp_ready(consume[b]),
      .io_read_resp_bits_fromDMA(from_dma[b]),.io_read_resp_bits_read_a(read_a[b]),
      .io_read_resp_bits_read_d(read_d[b]),.io_read_resp_bits_lut_halves(tag[b]),
      .io_read_resp_bits_data(rdata[b]),
      .io_write_valid(wr),.io_write_ready(wr_ready[b]),
      .io_write_addr(physical[who][13:2]),.io_write_data(wdata[who]),
      .io_write_mask_0(enables[0]),
      .io_write_mask_1(enables[1]),
      .io_write_mask_2(enables[2]),
      .io_write_mask_3(enables[3]),
      .io_write_mask_4(enables[4]),
      .io_write_mask_5(enables[5]),
      .io_write_mask_6(enables[6]),
      .io_write_mask_7(enables[7]),
      .io_write_mask_8(enables[8]),
      .io_write_mask_9(enables[9]),
      .io_write_mask_10(enables[10]),
      .io_write_mask_11(enables[11]),
      .io_write_mask_12(enables[12]),
      .io_write_mask_13(enables[13]),
      .io_write_mask_14(enables[14]),
      .io_write_mask_15(enables[15]));
  end
  logic [127:0] model[16384];
  int seq[4], start[4], done, cycle, seed, conflicts, blocked, target, responses;
  logic [3:0] wait_resp,retire;
  int hist[30001],acc;
  function automatic int location(int p,int s,int i);
    case(p)
      0,5: return 4*i+s;
      1: return 4096*s+4*i+s;
      2: return 4096*s+4*i;
      3: return 4096*s+(i*17+seed)%4096;
      default: return 4096*s+(i*31+seed+3*s)%4096;
    endcase
  endfunction
  bit used[16384];
  initial begin
    for(int i=0;i<16384;i++) begin
      if(used[map_addr(14'(i))]) $fatal(1,"aliased row %d",i);
      used[map_addr(14'(i))]=1;
    end
    if(!$value$plusargs("seed=%d",seed)) $fatal(1,"seed");
    offer=0; reset=1; consume=0;
    repeat(4) @(negedge clock);
    reset=0;
    for(int p=0;p<6;p++) begin
      done=0; cycle=0; conflicts=0; blocked=0; responses=0; wait_resp=0;
      target=(p==0 || p==5) ? 4096 : 512;
      for(int s=0;s<4;s++) seq[s]=0;
      for(int j=0;j<=30000;j++) hist[j]=0;
      while(done<4*target && cycle<30000) begin
        for(int s=0;s<4;s++) begin
          if(seq[s]<target && !wait_resp[s] && !offer[s]) begin
            offer[s]=1; start[s]=cycle;
            address[s]=14'(location(p,s,seq[s]));
            write[s]=(p==0 || (p==4 && seq[s]%3==0));
            mask[s]=p==0 ? '1 : 16'(seed*9+seq[s]*43+s);
            for(int j=0;j<16;j++) wdata[s][8*j+:8]=8'(seed+seq[s]*13+s*29+j*7+seq[s]/256+p);
          end
          consume[s]=p!=4 || (cycle+s+seed)%9>=4;
        end
        @(posedge clock);
        take=offer & ready; retire=0;
        conflicts+=$countones(offer)-$countones(select_bank);
        blocked+=$countones(offer & ~ready);
        for(int b=0;b<4;b++) if(valid[b] && consume[b]) begin
          int s;
          s=int'(tag[b][1:0]);
          if(!wait_resp[s] || retire[s] || 2'(b)!=physical[s][1:0] ||
             tag[b][11:2]!=address[s][11:2] || from_dma[b]!=s[0] || read_a[b]!=s[1] ||
             read_d[b]!=(^s[1:0]) || rdata[b]!==model[address[s]]) $fatal(1,"bank response s=%d b=%d tag=%x addr=%x physical=%x got=%x expected=%x",s,b,tag[b],address[s],physical[s],rdata[b],model[address[s]]);
          retire[s]=1; responses++;
        end
        @(negedge clock);
        for(int s=0;s<4;s++) begin
          if(take[s]) begin
            offer[s]=0;
            if(write[s]) begin
              for(int j=0;j<16;j++)
                if(mask[s][j]) model[address[s]][8*j+:8]=wdata[s][8*j+:8];
              retire[s]=1;
            end else wait_resp[s]=1;
          end
          if(retire[s]) begin
            wait_resp[s]=0;
            hist[cycle-start[s]+1]++; seq[s]++; done++;
          end
        end
        cycle++;
      end
      if(done!=4*target || |wait_resp || |offer) $fatal(1,"bank drain");
      acc=0;
      for(int j=1;j<=30000;j++) begin
        acc+=hist[j];
        if(acc*100>=99*done) begin
          $write("BANK profile=%0d operations=%0d reads=%0d cycles=%0d conflicts=%0d blocked=%0d p99=%0d hist=",p,done,responses,cycle,conflicts,blocked,j);
          break;
        end
      end
      for(int j=1;j<=cycle;j++) if(hist[j]>0) $write("%0d:%0d,",j,hist[j]);
      $display("");
    end
    $finish;
  end
endmodule
