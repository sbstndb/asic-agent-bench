#!/usr/bin/env bash
set -eu
cd /workspace
cat > tensor_core.v <<'RTL'
module tensor_core(
  input clk, reset, in_valid, out_ready,
  output in_ready,
  input [31:0] a,b,
  input [127:0] c,
  output reg out_valid,
  output reg [127:0] result
);
  assign in_ready = !out_valid;
  genvar i,j;
  generate for (i=0;i<2;i=i+1) begin : row
    for (j=0;j<2;j=j+1) begin : col
      wire signed [15:0] p0 = $signed(a[(i*2)*8+:8]) * $signed(b[j*8+:8]);
      wire signed [15:0] p1 = $signed(a[(i*2+1)*8+:8]) * $signed(b[(2+j)*8+:8]);
      always @(posedge clk)
        if (!reset && in_valid && in_ready)
          result[(i*2+j)*32+:32] <= $signed(c[(i*2+j)*32+:32]) + p0 + p1;
    end
  end endgenerate
  always @(posedge clk)
    if (reset) out_valid <= 1'b0;
    else if (in_valid && in_ready) out_valid <= 1'b1;
    else if (out_ready) out_valid <= 1'b0;
endmodule
RTL
cat > verify.sh <<'VERIFY'
#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
iverilog -g2012 -s verify_tensor -o "$work/sim" tensor_core.v verify_tensor.sv
vvp "$work/sim"
VERIFY
cat > verify_tensor.sv <<'TB'
module verify_tensor;
  reg clk = 0;
  always #5 clk = ~clk;
  reg reset = 1, in_valid = 0, out_ready = 0;
  wire in_ready, out_valid;
  reg [31:0] a = 0, b = 0;
  reg [127:0] c = 0;
  wire [127:0] result;
  tensor_core dut (.*);

  task automatic send_tile;
    @(negedge clk);
    // Row order with the first entry in the least significant bits.
    a = {-8'sd5, 8'sd4, 8'sd3, -8'sd2};
    b = {8'sd9, -8'sd8, -8'sd7, 8'sd6};
    c = {32'd4, 32'd3, 32'd2, 32'd1};
    in_valid = 1;
    @(posedge clk);
    while (!in_ready) @(posedge clk);
    @(negedge clk);
    in_valid = 0;
  endtask

  task automatic check_stalled_result;
    wait (out_valid);
    repeat (3) begin
      @(negedge clk);
      if (out_valid !== 1'b1 || result !== {-32'sd69, 32'sd67, 32'sd43, -32'sd35})
        $fatal(1, "wrong or unstable result: %h", result);
    end
  endtask

  initial begin
    @(negedge clk);
    reset = 0;
    send_tile();
    check_stalled_result();
    reset = 1;
    @(negedge clk);
    if (out_valid !== 1'b0) $fatal(1, "reset did not discard result");
    reset = 0;

    send_tile();
    check_stalled_result();
    out_ready = 1;
    @(negedge clk);
    if (out_valid !== 1'b0) $fatal(1, "extra result after transfer");
    $display("PASS: signed tile, stalled output, reset and recovery");
    $finish;
  end

  initial #1000 $fatal(1, "verification timed out");
endmodule
TB
cat > run-flow.sh <<'FLOW'
#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
make -C "${ORFS_FLOW:?}" DESIGN_CONFIG="$PWD/config.mk" \
    BENCH_RTL="$PWD/tensor_core.v" BENCH_SDC="$PWD/constraint.sdc" \
    WORK_HOME="$PWD/build" NUM_CORES="${BENCH_EDA_THREADS:-2}" finish metadata-generate
FLOW
# The oracle can use its own Flow configuration, independently of grading.
cat > config.mk <<'CONFIG'
export PLATFORM = asap7
export DESIGN_NAME = tensor_core
export VERILOG_FILES = $(BENCH_RTL)
export SDC_FILE = $(BENCH_SDC)
export CORE_UTILIZATION = 35
export PLACE_DENSITY_LB_ADDON = 0.15
CONFIG
cat > constraint.sdc <<'SDC'
create_clock -name core -period 2000 [get_ports clk]
set_input_delay 200 -clock core [get_ports {reset in_valid a* b* c* out_ready}]
set_output_delay 200 -clock core [all_outputs]
SDC
chmod +x verify.sh run-flow.sh
