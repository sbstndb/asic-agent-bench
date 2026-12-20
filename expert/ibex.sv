// Fixed-length, aligned instruction traces with in-order delayed responses.
module probe;
  logic clk=0, rst_n=0, redirect, ready, valid, req, grant, rsp, err, err2;
  logic [31:0] pc, insn, target, addr, word_in;
  always #5 clk=~clk;
  ibex_prefetch_buffer dut(
    .clk_i(clk),.rst_ni(rst_n),.req_i(1'b1),.branch_i(redirect),.addr_i(target),
    .ready_i(ready),.valid_o(valid),.rdata_o(insn),.addr_o(pc),
    .err_o(err),.err_plus2_o(err2),.cheriot_force_uc_i(1'b0),
    .instr_req_o(req),.instr_gnt_i(grant),.instr_addr_o(addr),
    .instr_rdata_i(word_in),.instr_err_i(1'b0),.instr_rvalid_i(rsp),.busy_o());
  function automatic logic [31:0] word_at(input logic [31:0] address);
    return (address ^ 32'h51ab_3800) | 3;
  endfunction
  int due[16], data[16];
  int head, tail, expected, count, cycles, redirects;
  logic held;
  int pause_start, pause_length;
  logic [31:0] prior;
  initial begin
    if ($value$plusargs("pause=%d",pause_start)) begin
      if (!$value$plusargs("duration=%d",pause_length) || pause_length<1)
        $fatal(1,"missing stall duration");
    end
    for(int profile=0;profile<3;profile++) begin
      rst_n=0; redirect=0; ready=0; grant=0; rsp=0; target=0;
      repeat(4) @(negedge clk);
      rst_n=1; cycles=0; count=0; head=0; tail=0; held=0; redirects=0;
      while(count<4096 && cycles<50000) begin
        redirect=cycles==0 || (profile==2 && cycles%43==29);
        if(redirect) begin
          target=32'h1000+redirects*256;
          expected=target; redirects++;
        end
        ready=!redirect && !(cycles>=pause_start && cycles<pause_start+pause_length) && (profile==0 || cycles%9!=2);
        grant=profile==0 || cycles%7!=4;
        rsp=head<tail && due[head%16]==cycles;
        word_in=rsp ? data[head%16] : 0;
        @(posedge clk);
        if(held && (!req || addr!=prior)) $fatal(1,"unstable bus request");
        held=req && !grant; prior=addr;
        if(rsp) head++;
        if(req && grant) begin
          if(tail-head>=16 || addr[1:0]!=0) $fatal(1,"invalid fetch");
          due[tail%16]=cycles+(profile==0 ? 1 : 5);
          data[tail%16]=word_at(addr); tail++;
        end
        if(ready && valid) begin
          if(pc!=expected || insn!=word_at(expected) || err || err2)
            $fatal(1,"PC or instruction mismatch at %h",expected);
          expected+=4; count++;
        end
        cycles++;
        @(negedge clk);
      end
      if(count!=4096) $fatal(1,"fetch stalled");
      $display("Ibex profile=%0d fetched=%0d cycles=%0d requests=%0d",profile,count,cycles,tail);
    end
    $finish;
  end
endmodule
