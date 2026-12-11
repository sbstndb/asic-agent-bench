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
  typedef enum logic [2:0] {FETCH, INSTRUCTION, EXECUTE, REQUEST, RESPONSE} state_t;
  state_t state;
  logic [31:0] regs [1:31];
  logic [31:1] initialized;
  logic [31:0] pc, insn, result, next_pc;
  logic memory_insn, store, reg_write;
  wire [6:0] opcode = insn[6:0];
  wire [4:0] rd = insn[11:7];
  wire [4:0] rs1 = insn[19:15], rs2 = insn[24:20];
  wire [31:1] select_a, select_b;
  wire [31:0] a, b;
  for (genvar word_index = 1; word_index <= 31; word_index++) begin : read_select
    assign select_a[word_index] = initialized[word_index] && rs1 == word_index;
    assign select_b[word_index] = initialized[word_index] && rs2 == word_index;
  end
  for (genvar bit_index = 0; bit_index < 32; bit_index++) begin : read_bits
    wire [31:1] a_bits, b_bits;
    for (genvar word_index = 1; word_index <= 31; word_index++) begin : read_words
      assign a_bits[word_index] = select_a[word_index] && regs[word_index][bit_index];
      assign b_bits[word_index] = select_b[word_index] && regs[word_index][bit_index];
    end
    assign a[bit_index] = |a_bits;
    assign b[bit_index] = |b_bits;
  end
  wire [31:0] imm_i = {{20{insn[31]}}, insn[31:20]};
  wire [31:0] imm_s = {{20{insn[31]}}, insn[31:25], insn[11:7]};
  wire [31:0] imm_b = {{19{insn[31]}}, insn[31], insn[7], insn[30:25], insn[11:8], 1'b0};
  wire [31:0] imm_j = {{11{insn[31]}}, insn[31], insn[19:12], insn[20], insn[30:21], 1'b0};

  logic [31:0] add_left, add_right;
  logic subtract;
  wire [31:0] sum = add_left + (add_right ^ {32{subtract}}) + {31'b0, subtract};

  always @* begin
    add_left = a;
    add_right = b;
    subtract = 0;
    case (opcode)
      7'h33: subtract = insn[30];
      7'h13, 7'h03: add_right = imm_i;
      7'h23: add_right = imm_s;
      7'h63: begin add_left = pc; add_right = imm_b; end
      7'h6f: begin add_left = pc; add_right = imm_j; end
      default: begin end
    endcase
  end

  always @* begin
    result = sum;
    next_pc = pc + 4;
    reg_write = 0;
    memory_insn = 0;
    store = 0;
    case (opcode)
      7'h33: begin
        reg_write = 1;
        case (insn[14:12])
          3'd4: result = a ^ b;
          3'd6: result = a | b;
          3'd7: result = a & b;
          default: result = sum;
        endcase
      end
      7'h13: reg_write = 1;
      7'h03: begin memory_insn = 1; reg_write = 1; end
      7'h23: begin memory_insn = 1; store = 1; end
      7'h63: if ((a == b) ^ insn[12]) next_pc = sum;
      7'h6f: begin result = pc + 4; next_pc = sum; reg_write = 1; end
      default: begin end
    endcase
  end

  assign i_req_valid = !reset && state == FETCH;
  assign i_addr = pc;
  assign i_rsp_ready = !reset && state == INSTRUCTION;
  assign d_req_valid = !reset && state == REQUEST;
  assign d_write = store;
  assign d_addr = result;
  assign d_wdata = b;
  assign d_rsp_ready = !reset && state == RESPONSE;

  assign retire_valid = !reset &&
      ((state == EXECUTE && !memory_insn) || (state == RESPONSE && d_rsp_valid));
  assign retire_pc = pc;
  assign retire_insn = insn;
  assign retire_reg_write = reg_write && rd != 0;
  assign retire_rd = rd;
  assign retire_value = memory_insn ? d_rdata : result;
  assign retire_store = store;
  assign retire_addr = result;
  assign retire_data = b;

  always_ff @(posedge clk) begin
    if (reset) begin
      state <= FETCH;
      pc <= 0;
      insn <= 0;
      initialized <= 0;
    end else begin
      case (state)
        FETCH: if (i_req_ready) state <= INSTRUCTION;
        INSTRUCTION: if (i_rsp_valid) begin
          insn <= i_rdata;
          state <= EXECUTE;
        end
        EXECUTE: if (memory_insn) state <= REQUEST;
        REQUEST: if (d_req_ready) state <= RESPONSE;
        RESPONSE: begin end
        default: state <= FETCH;
      endcase
      if (retire_valid) begin
        if (retire_reg_write) begin
          regs[rd] <= retire_value;
          initialized[rd] <= 1;
        end
        pc <= next_pc;
        state <= FETCH;
      end
    end
  end
endmodule
