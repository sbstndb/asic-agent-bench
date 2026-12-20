module probe;
  import ibex_pkg::*;
  logic clk=0, rst_n=0, req, valid, write, access, grant;
  logic [31:0] addr, word_in, dst, value;
  logic [3:0] mask;
  logic data_valid; logic [31:0] read_data;
  always #5 clk=~clk;
  ibex_top dut(.clk_i(clk),.rst_ni(rst_n),.test_en_i(0),.scan_rst_ni(1),
    .hart_id_i(0),.boot_addr_i(0),.fetch_enable_i(IbexMuBiOn),
    .cheriot_enable_i(IbexMuBiOff),.cheriot_enable_shadow_i(IbexMuBiOff),
    .cheriot_enable_cmp_i(IbexMuBiOff),.mcounteren_writable_i(IbexMuBiOff),
    .instr_req_o(req),.instr_addr_o(addr),.instr_gnt_i(grant),.instr_err_i(0),
    .instr_rvalid_i(valid),.instr_rdata_i(word_in),.instr_rdata_intg_i(0),
    .data_req_o(access),.data_addr_o(dst),.data_be_o(mask),.data_we_o(write),
    .data_wdata_o(value),.data_gnt_i(1),.data_rvalid_i(data_valid),.data_err_i(0),
    .data_tag_i(IbexMuBiOff),.data_rdata_i(read_data),.data_rdata_intg_i(0),
    .debug_req_i(0),.irq_software_i(0),.irq_timer_i(0),.irq_external_i(0),
    .irq_fast_i(0),.irq_nm_i(0),.scramble_key_valid_i(0),.scramble_key_i(0),
    .scramble_nonce_i(0),.trvk_heap_base_addr_i(0),.trvk_revbm_gnt_i(0),
    .trvk_revbm_rvalid_i(0),.trvk_revbm_rdata_i(0),.trvk_revbm_rdata_intg_i(0),
    .trvk_revbm_err_i(0),.ram_cfg_icache_tag_i('0),.ram_cfg_icache_data_i('0));

  logic [31:0] ram[0:32767];
  int due[16], data[16], head, tail, latency, first_cycle, first_req;
  logic pending;
  logic [31:0] response;
  string image, trace_file;
  logic [31:0] expected[0:639], state, held_addr;
  int trace_length, seen, last_due, delay;
  logic held, measuring;
  int offer, offered[16], histogram[0:255], samples, cumulative, p99;
  initial begin
    if (!$value$plusargs("image=%s", image) || !$value$plusargs("latency=%d",latency))
      $fatal(1,"missing program or latency");
    if ($value$plusargs("trace=%s",trace_file)) begin
      if (!$value$plusargs("length=%d",trace_length) || trace_length<1 || trace_length>640 ||
          !$value$plusargs("seed=%d",state) || state==0) $fatal(1,"invalid trace");
      $readmemh(trace_file,expected,0,trace_length-1);
    end
    for (int i=0;i<32768;i++) ram[i]=0;
    $readmemh(image,ram);
    repeat(6) @(negedge clk);
    rst_n=1;
    for (int cycle=0;cycle<5000000;cycle++) begin
      grant=trace_length==0 ? cycle%11!=6 : state[2:0]>=2;
      state=state ^ (state<<13);
      state=state ^ (state>>17);
      state=state ^ (state<<5);
      valid=head<tail && due[head%16]==cycle;
      word_in=valid ? data[head%16] : 0;
      data_valid=pending;
      read_data=response;
      @(posedge clk);
      if(held && (!req || addr!=held_addr)) $fatal(1,"unstable instruction request");
      if(req && !held) offer=cycle;
      held=req && !grant;
      held_addr=addr;
      if(valid) begin
        if(measuring) begin
          if(cycle-offered[head%16]>255) $fatal(1,"latency out of range");
          histogram[cycle-offered[head%16]]++;
          samples++;
        end
        head++;
      end
      if(req && grant) begin
        if(tail-head>=16 || addr<128 || addr>=131072 || addr[1:0]!=0) $fatal(1,"bad fetch %x",addr);
        offered[tail%16]=offer;
        data[tail%16]=ram[addr[16:2]];
        delay=latency+(trace_length==0 ? 0 : int'(state[5:3]));
        last_due=cycle+delay>last_due ? cycle+delay : last_due+1;
        due[tail%16]=last_due;
        tail++;
      end
      pending=access;
      response=0;
      if(access) begin
        if(trace_length!=0 && write && mask==15 && dst==131080) begin
          if(seen>=trace_length || value!==expected[seen])
            $fatal(1,"trace mismatch at %d got %x expected %x",seen,value,expected[seen]);
          seen++;
        end else if(write && mask==15 && dst==131072) begin
          if(seen!=trace_length) $fatal(1,"incomplete trace");
          if(value!=0) $fatal(1,"program error %d",value);
          $display("PASS cycles=%0d requests=%0d",cycle+1,tail);
          $finish;
        end else if(trace_length!=0) $fatal(1,"unexpected trace data transaction");
        else if(write && mask==15 && dst==131076) begin
          if(value==1 && first_cycle==0) begin measuring=1; first_cycle=cycle; first_req=tail; end
          else if(value==0 && measuring && samples>0) begin
            measuring=0;
            for(int j=1;j<=255;j++) begin
              cumulative+=histogram[j];
              if(p99==0 && cumulative*100>=samples*99) p99=j;
            end
            $display("P99 cycles=%0d samples=%0d",p99,samples);
            $display("KERNEL cycles=%0d requests=%0d",cycle-first_cycle,tail-first_req);
          end
          else $fatal(1,"invalid measurement marker");
        end else begin
          if(dst>=131072) $fatal(1,"bad data address %x",dst);
          response=ram[dst[16:2]];
          if(write) for(int b=0;b<4;b++)
            if(mask[b]) ram[dst[16:2]][b*8+:8]=value[b*8+:8];
        end
      end
      @(negedge clk);
    end
    $fatal(1,"timeout");
  end
endmodule
