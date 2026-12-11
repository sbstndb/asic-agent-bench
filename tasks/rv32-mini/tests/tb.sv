module tb;
  reg clk=0, reset=1;
  always #5 clk=~clk;

  wire i_req_valid, i_rsp_ready, d_req_valid, d_rsp_ready, d_write;
  wire [31:0] i_addr, d_addr, d_wdata;
  reg i_pending=0, d_pending=0;
  reg [31:0] i_rdata, d_rdata;
  integer i_delay=0, d_delay=0, cycles=0;
  integer i_requests=0, d_requests=0, d_acks=0, d_retires=0, retired=0;
  bit slow;
  wire i_req_ready = !reset && !i_pending && (!slow || cycles%5 >= 2);
  wire d_req_ready = !reset && !d_pending && (!slow || cycles%7 >= 3);
  wire i_rsp_valid = i_pending && i_delay == 0;
  wire d_rsp_valid = d_pending && d_delay == 0;

  wire retire_valid, retire_reg_write, retire_store;
  wire [31:0] retire_pc, retire_insn, retire_value, retire_addr, retire_data;
  wire [4:0] retire_rd;
  core dut(.*);

  reg [31:0] rom [0:1023], ram [0:1023];
  reg held_i=0, held_d=0;
  reg [31:0] previous_i;
  reg [64:0] previous_d;
  integer retire_file, memory_file, count, n;
  reg [31:0] pc, insn, rd, value, address, data;
  reg [31:0] expect_write, expect_store, expect_access;
  string image;

  initial begin
    slow = $test$plusargs("slow");
    if (!$value$plusargs("image=%s", image)) $fatal(1,"missing image");
    retire_file = $fopen("retire","r");
    memory_file = $fopen("memory","r");
    if (!retire_file || !memory_file) $fatal(1,"missing expectations");
    for (n=0; n<1024; n=n+1) rom[n]=0;
    $readmemh(image, rom);
    for (n=0; n<1024; n=n+1) ram[n]=rom[n];
    repeat (2) @(negedge clk);
    reset=0;
  end

  always @(posedge clk) if (!reset) begin
    cycles <= cycles + 1;
    if (cycles >= 3000) $fatal(1,"timeout after %0d retired instructions", retired);
    if (held_i && {i_req_valid,i_addr} !== {1'b1,previous_i})
      $fatal(1,"instruction request changed under backpressure");
    if (held_d && {d_req_valid,d_write,d_addr,d_wdata} !== {1'b1,previous_d})
      $fatal(1,"data request changed under backpressure");
    held_i = i_req_valid && !i_req_ready;
    held_d = d_req_valid && !d_req_ready;
    previous_i = i_addr;
    previous_d = {d_write,d_addr,d_wdata};

    if (i_pending && i_delay > 0) i_delay <= i_delay - 1;
    if (d_pending && d_delay > 0) d_delay <= d_delay - 1;
    if (i_rsp_valid && i_rsp_ready) i_pending <= 0;
    if (d_rsp_valid && d_rsp_ready) begin
      d_pending <= 0;
      d_acks = d_acks + 1;
    end
    if (i_req_valid && i_req_ready) begin
      if (i_addr[1:0] !== 0) $fatal(1,"misaligned fetch");
      i_rdata <= i_addr < 4096 ? rom[i_addr[11:2]] : 0;
      i_pending <= 1;
      i_delay <= slow ? (i_requests*3+1)%5 : 0;
      i_requests = i_requests+1;
    end
    if (d_req_valid && d_req_ready) begin
      count = $fscanf(memory_file,"%h %h %h",expect_store,address,data);
      if (count != 3 || d_addr !== address || d_write !== expect_store[0])
        $fatal(1,"unexpected data request %0d at %h",d_requests,d_addr);
      if (d_addr[1:0] !== 0 || d_addr >= 4096) $fatal(1,"bad data address");
      if (d_write) begin
        if (d_wdata !== data) $fatal(1,"store data at %h",d_addr);
        ram[d_addr[11:2]] <= d_wdata;
      end else if (ram[d_addr[11:2]] !== data) begin
        $fatal(1,"load value at %h",d_addr);
      end
      d_rdata <= ram[d_addr[11:2]];
      d_pending <= 1;
      d_delay <= slow ? (d_requests*5+2)%7 : 0;
      d_requests = d_requests+1;
    end
    if (retire_valid) begin
      count = $fscanf(retire_file,"%h %h %h %h %h %h %h %h %h",
                      pc,insn,expect_write,rd,value,expect_store,address,data,expect_access);
      if (count != 9 || {retire_pc,retire_insn} !== {pc,insn})
        $fatal(1,"retirement %0d: expected %h/%h, got %h/%h",retired,pc,insn,retire_pc,retire_insn);
      if (retire_reg_write !== expect_write[0] ||
          (expect_write && {retire_rd,retire_value} !== {rd[4:0],value}))
        $fatal(1,"incorrect register effect at PC %h",pc);
      if (retire_store !== expect_store[0] ||
          (expect_store && {retire_addr,retire_data} !== {address,data}))
        $fatal(1,"incorrect store effect at PC %h",pc);
      if (expect_access) begin
        d_retires = d_retires + 1;
        if (d_acks < d_retires) $fatal(1,"memory operation retired before response");
      end
      retired = retired + 1;
      if (expect_store && address==32'h200) begin
        if ($fscanf(retire_file,"%h",pc) == 1 || $fscanf(memory_file,"%h",pc) == 1 ||
            d_requests != d_retires || d_requests != d_acks)
          $fatal(1,"trace and memory counts disagree at completion");
        $display("RESULT %0d %0d",cycles+1,retired);
        $finish;
      end
    end
  end
endmodule
