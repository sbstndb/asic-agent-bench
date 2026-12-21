module tb;
  bit clock,reset;
  always #5 clock=!clock;
  logic req,ready,iv,ir,ov,orr,acc,add,wide,last;
  logic [127:0] beat;
  logic [511:0] data;
  logic [63:0] mask;
  logic [13:0] addr;
  int seed, profile, sent, beats, done, row, cycles, useful, blocked, rows;
  function automatic int width_bytes(int i);
    return profile==3 || (profile==4 && i%3==0) ? 64 : 16;
  endfunction
  // Profile 5 is an unscored protocol check with narrow accumulator writes.
  function automatic bit destination_acc(int i);
    return profile==5 || width_bytes(i)==64;
  endfunction
  function automatic int lg(int i);
    return profile==0 ? 6 : 4+(seed+i*17)%3;
  endfunction
  function automatic int skip(int i);
    return profile==0 ? 0 : (seed+i*31)%(1<<lg(i));
  endfunction
  function automatic int offset_bytes(int i);
    if(profile==5) return (seed/17+i*6)%16;
    return profile<=1 ? 0 : (seed+i*5)%width_bytes(i);
  endfunction
  function automatic int size_bytes(int i);
    int left;
    left=(1<<lg(i))-skip(i);
    return profile<=1 ? left : 1+(seed*13+i*37)%left;
  endfunction
  function automatic int base(int i);
    return (seed+i*19)%2000;
  endfunction
  function automatic logic [7:0] payload(int i,int b);
    return 8'(seed*3+i*53+b*11+i*b);
  endfunction
  logic [5:0] req_shift;
  logic [13:0] req_addr;
  logic [0:0] req_is_acc;
  logic [0:0] req_accumulate;
  logic [0:0] req_has_acc_bitwidth;
  logic [15:0] req_block_stride;
  logic [8:0] req_spad_row_offset;
  logic [2:0] req_lg_len_req;
  logic [6:0] req_bytes_to_read;
  logic [1:0] req_cmd_id;
  BeatMerger dut(
    .clock,.reset,.io_req_ready(ready),.io_req_valid(req),
    .io_req_bits_shift(req_shift),.io_req_bits_addr(req_addr),
    .io_req_bits_is_acc(req_is_acc),.io_req_bits_accumulate(req_accumulate),
    .io_req_bits_has_acc_bitwidth(req_has_acc_bitwidth),.io_req_bits_scale('0),
    .io_req_bits_repeats('0),.io_req_bits_pixel_repeats('0),.io_req_bits_len('0),
    .io_req_bits_block_stride(req_block_stride),.io_req_bits_spad_row_offset(req_spad_row_offset),
    .io_req_bits_lg_len_req(req_lg_len_req),.io_req_bits_bytes_to_read(req_bytes_to_read),
    .io_req_bits_cmd_id(req_cmd_id),.io_in_valid(iv),.io_in_ready(ir),.io_in_bits(beat),
    .io_out_valid(ov),.io_out_ready(orr),.io_out_bits_data(data),.io_out_bits_addr(addr),
    .io_out_bits_is_acc(acc),.io_out_bits_accumulate(add),.io_out_bits_has_acc_bitwidth(wide),
    .io_out_bits_mask_0(mask[0]),
    .io_out_bits_mask_1(mask[1]),
    .io_out_bits_mask_2(mask[2]),
    .io_out_bits_mask_3(mask[3]),
    .io_out_bits_mask_4(mask[4]),
    .io_out_bits_mask_5(mask[5]),
    .io_out_bits_mask_6(mask[6]),
    .io_out_bits_mask_7(mask[7]),
    .io_out_bits_mask_8(mask[8]),
    .io_out_bits_mask_9(mask[9]),
    .io_out_bits_mask_10(mask[10]),
    .io_out_bits_mask_11(mask[11]),
    .io_out_bits_mask_12(mask[12]),
    .io_out_bits_mask_13(mask[13]),
    .io_out_bits_mask_14(mask[14]),
    .io_out_bits_mask_15(mask[15]),
    .io_out_bits_mask_16(mask[16]),
    .io_out_bits_mask_17(mask[17]),
    .io_out_bits_mask_18(mask[18]),
    .io_out_bits_mask_19(mask[19]),
    .io_out_bits_mask_20(mask[20]),
    .io_out_bits_mask_21(mask[21]),
    .io_out_bits_mask_22(mask[22]),
    .io_out_bits_mask_23(mask[23]),
    .io_out_bits_mask_24(mask[24]),
    .io_out_bits_mask_25(mask[25]),
    .io_out_bits_mask_26(mask[26]),
    .io_out_bits_mask_27(mask[27]),
    .io_out_bits_mask_28(mask[28]),
    .io_out_bits_mask_29(mask[29]),
    .io_out_bits_mask_30(mask[30]),
    .io_out_bits_mask_31(mask[31]),
    .io_out_bits_mask_32(mask[32]),
    .io_out_bits_mask_33(mask[33]),
    .io_out_bits_mask_34(mask[34]),
    .io_out_bits_mask_35(mask[35]),
    .io_out_bits_mask_36(mask[36]),
    .io_out_bits_mask_37(mask[37]),
    .io_out_bits_mask_38(mask[38]),
    .io_out_bits_mask_39(mask[39]),
    .io_out_bits_mask_40(mask[40]),
    .io_out_bits_mask_41(mask[41]),
    .io_out_bits_mask_42(mask[42]),
    .io_out_bits_mask_43(mask[43]),
    .io_out_bits_mask_44(mask[44]),
    .io_out_bits_mask_45(mask[45]),
    .io_out_bits_mask_46(mask[46]),
    .io_out_bits_mask_47(mask[47]),
    .io_out_bits_mask_48(mask[48]),
    .io_out_bits_mask_49(mask[49]),
    .io_out_bits_mask_50(mask[50]),
    .io_out_bits_mask_51(mask[51]),
    .io_out_bits_mask_52(mask[52]),
    .io_out_bits_mask_53(mask[53]),
    .io_out_bits_mask_54(mask[54]),
    .io_out_bits_mask_55(mask[55]),
    .io_out_bits_mask_56(mask[56]),
    .io_out_bits_mask_57(mask[57]),
    .io_out_bits_mask_58(mask[58]),
    .io_out_bits_mask_59(mask[59]),
    .io_out_bits_mask_60(mask[60]),
    .io_out_bits_mask_61(mask[61]),
    .io_out_bits_mask_62(mask[62]),
    .io_out_bits_mask_63(mask[63]),
    .io_out_bits_last(last));
  int in_cmd, beat_index, start[256], hist[20001], cumulative;
  initial begin
    if(!$value$plusargs("seed=%d",seed)) $fatal(1,"seed");
    for(profile=0;profile<6;profile++) begin
      reset=1; req=0; iv=0; orr=0;
      sent=0; in_cmd=0; beat_index=0; done=0; beats=0; row=0; cycles=0;
      blocked=0; useful=0; rows=0; cumulative=0;
      for(int j=0;j<=20000;j++) hist[j]=0;
      repeat(4) @(negedge clock);
      reset=0;
      while((done<256 || in_cmd<256) && cycles<20000) begin
        // Drive fields together, including the first request after a profile change.
        req_shift=6'(skip(sent));
        req_addr=14'(base(sent));
        req_is_acc=destination_acc(sent);
        req_accumulate=sent%2==1;
        req_has_acc_bitwidth=width_bytes(sent)==64;
        req_block_stride=16'(1+sent%5);
        req_spad_row_offset=9'(offset_bytes(sent));
        req_lg_len_req=3'(lg(sent));
        req_bytes_to_read=7'(size_bytes(sent));
        req_cmd_id=sent[1:0];
        if(!req && sent<256) begin req=1; start[sent]=cycles; end
        if(!iv && in_cmd<256 && (profile!=4 || (cycles+seed)%7>1)) iv=1;
        for(int b=0;b<16;b++) beat[8*b+:8]=payload(in_cmd,16*beat_index+b);
        orr=profile<2 || (seed+cycles)%11>=4;
        @(posedge clock);
        take_req=req && ready; take_beat=iv && ir;
        if(take_beat && in_cmd>=sent+int'(take_req)) $fatal(1,"beat before request");
        if(req && !ready) blocked++;
        if(ov && orr) begin
          int w, off, count;
          w=width_bytes(done); off=offset_bytes(done); count=size_bytes(done);
          if(done>=sent || int'(addr)!=base(done)+row*(1+done%5) ||
             acc!=destination_acc(done) || wide!=(w==64) || add!=(done%2==1) ||
             last!=((row+1)*w>=off+count)) $fatal(1,"DMA metadata cmd=%d row=%d addr=%d expected=%d acc=%d add=%d last=%d",done,row,addr,base(done),acc,add,last);
          for(int b=0;b<w;b++) begin
            int j;
            j=row*w+b-off;
            if(mask[b] !== (j>=0 && j<count)) $fatal(1,"bad byte mask");
            if(mask[b]) begin
              if(data[8*b+:8]!==payload(done,skip(done)+j)) $fatal(1,"bad payload");
              useful++;
            end
          end
          rows++;
          if(last) begin hist[cycles-start[done]+1]++; done++; row=0; end
          else row++;
        end
        @(negedge clock);
        if(take_beat) begin
          iv=0;
          beat_index++; beats++;
          if(beat_index*16==(1<<lg(in_cmd))) begin in_cmd++; beat_index=0; end
        end
        if(take_req) begin sent++; req=0; end
        if(sent>done+1 || sent>in_cmd+1) $fatal(1,"second outstanding request");
        cycles++;
      end
      if(sent!=256 || in_cmd!=256 || done!=256) $fatal(1,"DMA drain");
      req=0; iv=0; orr=1;
      repeat(5) begin @(posedge clock); if(ov) $fatal(1,"duplicate output"); @(negedge clock); end
      if(profile==5) continue;
      for(int j=1;j<=20000;j++) begin
        cumulative+=hist[j];
        if(cumulative>=254) begin
          $write("DMA profile=%0d cycles=%0d bytes=%0d beats=%0d rows=%0d blocked=%0d p99=%0d hist=",profile,cycles,useful,beats,rows,blocked,j);
          break;
        end
      end
      for(int j=1;j<=cycles;j++) if(hist[j]>0) $write("%0d:%0d,",j,hist[j]);
      $display("");
    end
    $finish;
  end
  bit take_req, take_beat;
endmodule
