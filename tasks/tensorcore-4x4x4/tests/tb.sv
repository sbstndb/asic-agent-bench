module tb;
  localparam COUNT=80;
  reg clk=0, reset=1, in_valid=0, mode_fp8=0, out_ready=0;
  reg [127:0] a,b;
  reg [511:0] c;
  wire in_ready,out_valid;
  wire [511:0] result;
  reg [1280:0] vectors[0:COUNT-1];
  reg [511:0] stalled_value;
  reg stalled=0;
  reg isolated=1;
  reg [511:0] isolated_expected;
  integer submitted=0, received=0, cycle=0, started;
  integer first_response=-1, first_accept=-1, final_response=-1;
  integer metrics_fd, events_fd, peak=0;
  integer acceptance[0:COUNT-1];
  string events;
  reg stream;

  integer isolated_latency[0:1];
  integer isolated_accept=-1, isolated_response=-1;
  string vector_file, metrics_file;
  mixed_tensor dut(.*);
  always #5 clk=~clk;

  always @(posedge clk) begin
    if (reset) begin
      submitted=0; received=0; stalled=0; cycle=0;
      isolated_accept=-1; isolated_response=-1;
    end else begin
      if (stalled && (!out_valid || result !== stalled_value))
        $fatal(1,"output changed under backpressure");
      if (in_valid && in_ready) begin
        if (first_accept<0 && !isolated) first_accept=cycle;
        if (isolated && isolated_accept<0) isolated_accept=cycle;
        if (stream && !isolated) acceptance[submitted]=cycle-first_accept;
        submitted=submitted+1;
      end
      if (isolated && out_valid && isolated_response<0) isolated_response=cycle;
      if (!isolated && out_valid && received==0 && first_response<0)
        first_response=cycle;
      if (out_valid && out_ready) begin
        if (received>=submitted) $fatal(1,"unsolicited output");
        if (isolated) begin
          if (result !== isolated_expected) $fatal(1,"isolated result");
        end else if (result !== vectors[received][511:0]) begin
          $display("expected %h",vectors[received][511:0]);
          $display("observed %h",result);
          $fatal(1,"wrong result for tile %0d, format %0d",received,vectors[received][1280]);
        end
        if (stream && !isolated)
          $fdisplay(events_fd,"%0d %0d %0d %0d",vectors[received][1280],
                    acceptance[received], cycle-first_accept, peak);
        received=received+1;
        if (!isolated && received==COUNT) final_response=cycle;
      end
      if (!isolated && submitted-received>peak) peak=submitted-received;
      stalled=out_valid && !out_ready;
      stalled_value=result;
      cycle=cycle+1;
    end
  end

  initial begin
    if (!$value$plusargs("vectors=%s",vector_file)) $fatal(1,"missing vector file");
    if (!$value$plusargs("metrics=%s",metrics_file)) $fatal(1,"missing metrics file");
    stream=$value$plusargs("events=%s",events);
    if (stream) events_fd=$fopen(events,"w");
    $readmemh(vector_file,vectors);
    repeat (3) @(negedge clk);
    reset=0;
    {mode_fp8,a,b,c}=vectors[1][1280:512];
    isolated_expected=vectors[1][511:0];
    in_valid=1; out_ready=0;
    // Reset after acceptance. A queued or in-flight tile must be discarded.
    wait(submitted==1);
    @(negedge clk); reset=1; in_valid=0;
    repeat (3) @(negedge clk);
    reset=0;
    repeat (3) @(negedge clk);
    if (out_valid) $fatal(1,"output after reset without transaction");
    for (integer format=0; format<2; format=format+1) begin
      {mode_fp8,a,b,c}=vectors[format][1280:512];
      isolated_expected=vectors[format][511:0];
      in_valid=1; out_ready=0;
      while (!submitted) @(negedge clk);
      in_valid=0;
      while (isolated_response<0 && cycle-isolated_accept<=128) @(negedge clk);
      if (isolated_response<0 || isolated_response-isolated_accept>128 || result !== isolated_expected)
        $fatal(1,"isolated result or latency for format %0d",format);
      isolated_latency[format]=isolated_response-isolated_accept;
      // The completed tile is still stalled at reset.
      reset=1;
      repeat(3) @(negedge clk);
      reset=0;
      repeat(3) @(negedge clk);
      if (out_valid) $fatal(1,"stale result after reset");
    end
    isolated=0;
    started=cycle;
    while (received<COUNT) begin
      if (submitted<COUNT) begin
        {mode_fp8,a,b,c}=vectors[submitted][1280:512];
        in_valid=1;
      end else in_valid=0;
      // The first result is deliberately blocked. A second tile must have
      // entered the accelerator already, exercising overlapped modes.
      out_ready=stream || (cycle>170) && (cycle%17>=7);
      if (!stream && first_response>=0 && received==0 && cycle==170 && submitted<2)
        $fatal(1,"did not accept another tile while the first result was stalled");
      if (first_accept>=0 && first_response<0 && cycle-first_accept>128)
        $fatal(1,"isolated tile exceeded 128 cycles");
      @(negedge clk);
      if (cycle-started>20000) $fatal(1,"burst timeout");
    end
    in_valid=0; out_ready=1;
    repeat (12) @(negedge clk);
    if (out_valid) $fatal(1,"extra result");
    metrics_fd=$fopen(metrics_file,"w");
    if (!metrics_fd) $fatal(1,"cannot write metrics");
    $fdisplay(metrics_fd,
      "{\"tiles\":%0d,\"first_response_cycles\":%0d,\"batch_cycles\":%0d,\"isolated_int8_cycles\":%0d,\"isolated_fp8_cycles\":%0d}",
      COUNT, first_response-first_accept,final_response-first_accept,isolated_latency[0],isolated_latency[1]);
    $fclose(metrics_fd);
    if (stream) $fclose(events_fd);
    $finish;
  end
endmodule
