// Independent byte scoreboard. Returns may interleave across live commands.
module tracker_tb;
  logic clock=0, reset=1;
  always #5 clock=~clock;
  logic io_alloc_valid, io_alloc_ready, io_request_returned_valid;
  logic io_cmd_completed_ready, io_cmd_completed_valid, io_busy;
  logic [7:0] io_alloc_bits_tag, io_cmd_completed_bits_tag;
  logic [10:0] io_alloc_bits_bytes_to_read, io_request_returned_bits_bytes_read;
  logic [1:0] io_alloc_bits_cmd_id, io_request_returned_bits_cmd_id, io_cmd_completed_bits_cmd_id;
  DMACommandTracker dut(.*);
  int remaining[4], tag[4], issued, completed, cycles, bytes, blocked, returns, found;
  logic [3:0] live;
  initial begin
    io_alloc_valid=0; io_request_returned_valid=0; io_cmd_completed_ready=0;
    for(int profile=0;profile<3;profile++) begin
      reset=1; live=0;
      issued=0; completed=0; cycles=0; bytes=0; blocked=0; returns=0;
      repeat(3) @(negedge clock);
      reset=0;
      while(completed<256 && cycles<25000) begin
        io_alloc_valid=issued<256;
        io_alloc_bits_tag=issued[7:0];
        io_alloc_bits_bytes_to_read=11'(1+((issued*157+1023)%1024));
        io_cmd_completed_ready=profile==0 || cycles%13>=6;
        found=-1;
        for(int j=0;j<4;j++) begin
          int id;
          id=(cycles*3+j)%4;
          if(found<0 && live[id] && remaining[id]>0) found=id;
        end
        io_request_returned_valid=found>=0 && (profile!=2 || cycles%5>=2);
        io_request_returned_bits_cmd_id=found[1:0];
        io_request_returned_bits_bytes_read=0;
        if(found>=0)
          io_request_returned_bits_bytes_read=11'(remaining[found]>64 ? 64 : remaining[found]);
        @(posedge clock);
        if(io_busy!== (|live) || io_alloc_ready!== (!(&live))) $fatal(1,"capacity");
        if(io_alloc_valid && !io_alloc_ready) blocked++;
        if(io_alloc_valid && io_alloc_ready) begin
          if(live[io_alloc_bits_cmd_id]) $fatal(1,"reused live id");
          live[io_alloc_bits_cmd_id]=1;
          remaining[io_alloc_bits_cmd_id]=int'(io_alloc_bits_bytes_to_read);
          tag[io_alloc_bits_cmd_id]=issued++;
        end
        if(io_cmd_completed_valid) begin
          if(!live[io_cmd_completed_bits_cmd_id] || remaining[io_cmd_completed_bits_cmd_id]!=0 ||
             int'(io_cmd_completed_bits_tag)!=tag[io_cmd_completed_bits_cmd_id])
            $fatal(1,"completion");
          if(io_cmd_completed_ready) begin
            live[io_cmd_completed_bits_cmd_id]=0; completed++;
          end
        end
        if(io_request_returned_valid) begin
          remaining[found]-=int'(io_request_returned_bits_bytes_read);
          bytes+=int'(io_request_returned_bits_bytes_read); returns++;
        end
        cycles++;
        @(negedge clock);
      end
      if(completed!=256 || issued!=256 || live!=0 || io_busy) $fatal(1,"drain");
      $display("DMA profile=%0d commands=%0d bytes=%0d returns=%0d cycles=%0d blocked=%0d",
               profile,completed,bytes,returns,cycles,blocked);
    end
    $finish;
  end
endmodule
