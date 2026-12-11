module core(
  input logic clk, reset,
  output logic i_req_valid,
  input logic i_req_ready,
  output logic [31:0] i_addr,
  input logic i_rsp_valid,
  output logic i_rsp_ready,
  input logic [31:0] i_rdata,
  output logic d_req_valid,
  input logic d_req_ready,
  output logic d_write,
  output logic [31:0] d_addr, d_wdata,
  input logic d_rsp_valid,
  output logic d_rsp_ready,
  input logic [31:0] d_rdata,
  output logic retire_valid,
  output logic [31:0] retire_pc, retire_insn,
  output logic retire_reg_write,
  output logic [4:0] retire_rd,
  output logic [31:0] retire_value,
  output logic retire_store,
  output logic [31:0] retire_addr, retire_data
);
  // Implement the core here.
endmodule
