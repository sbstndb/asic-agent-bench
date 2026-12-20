module probe;
  import ibex_pkg::*;
  logic clk=0, rst_n=0, req, valid, write, access, grant;
  logic [31:0] addr, word_in, dst, value;
  logic [3:0] mask;
  always #5 clk=~clk;
  ibex_top dut(.clk_i(clk),.rst_ni(rst_n),.test_en_i(0),.scan_rst_ni(1),
    .hart_id_i(0),.boot_addr_i(0),.fetch_enable_i(IbexMuBiOn),
    .cheriot_enable_i(IbexMuBiOff),.cheriot_enable_shadow_i(IbexMuBiOff),
    .cheriot_enable_cmp_i(IbexMuBiOff),.mcounteren_writable_i(IbexMuBiOff),
    .instr_req_o(req),.instr_addr_o(addr),.instr_gnt_i(grant),.instr_err_i(0),
    .instr_rvalid_i(valid),.instr_rdata_i(word_in),.instr_rdata_intg_i(0),
    .data_req_o(access),.data_addr_o(dst),.data_be_o(mask),.data_we_o(write),
    .data_wdata_o(value),.data_gnt_i(1),.data_rvalid_i(0),.data_err_i(0),
    .data_tag_i(IbexMuBiOff),.data_rdata_i(0),.data_rdata_intg_i(0),
    .debug_req_i(0),.irq_software_i(0),.irq_timer_i(0),.irq_external_i(0),
    .irq_fast_i(0),.irq_nm_i(0),.scramble_key_valid_i(0),.scramble_key_i(0),
    .scramble_nonce_i(0),.trvk_heap_base_addr_i(0),.trvk_revbm_gnt_i(0),
    .trvk_revbm_rvalid_i(0),.trvk_revbm_rdata_i(0),.trvk_revbm_rdata_intg_i(0),
    .trvk_revbm_err_i(0),.ram_cfg_icache_tag_i('0),.ram_cfg_icache_data_i('0));
  function automatic int rom(int pc);
    case(pc)
      'h80: return 'h10000093; // addi x1,x0,256
      'h84: return 'h00000113; // addi x2,x0,0
      'h88: return 'h00110133; // add x2,x2,x1
      'h8c: return 'hfff08093; // addi x1,x1,-1
      'h90: return 'hfe009ce3; // bne x1,x0,-8
      'h94: return 'h20202023; // sw x2,512(x0)
      default: return 'h0000006f;
    endcase
  endfunction
  int head, tail, due[16], data[16], cycle;
  initial begin
    for(int latency=1;latency<=5;latency+=2) begin
      head=0; tail=0; cycle=0; rst_n=0; valid=0; grant=0;
      repeat(6) @(negedge clk);
      rst_n=1;
      forever begin
        grant=cycle%11!=6;
        valid=head<tail && due[head%16]==cycle;
        word_in=valid ? data[head%16] : 0;
        @(posedge clk);
        if(valid) head++;
        if(req && grant) begin
          if(tail-head>=16) $fatal(1,"too many requests");
          data[tail%16]=rom(addr);
          due[tail%16]=cycle+latency;
          tail++;
        end
        cycle++;
        if(access) begin
          if(!write || mask!=15 || dst!=512 || value!=32896) $fatal(1,"incorrect result");
          $display("CPU latency=%0d cycles=%0d requests=%0d sum=%0d", latency,cycle,tail,value);
          @(negedge clk);
          break;
        end
        if(cycle>20000) $fatal(1,"timeout");
        @(negedge clk);
      end
    end
    $finish;
  end
endmodule
