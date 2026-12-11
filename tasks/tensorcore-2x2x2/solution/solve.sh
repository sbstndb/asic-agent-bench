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
cat > run-flow.sh <<'FLOW'
#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
make -C "${ORFS_FLOW:?}" DESIGN_CONFIG="$PWD/config.mk" \
    BENCH_RTL="$PWD/tensor_core.v" BENCH_SDC="$PWD/constraint.sdc" \
    WORK_HOME="$PWD/build" NUM_CORES=2 finish metadata-generate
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
chmod +x run-flow.sh
