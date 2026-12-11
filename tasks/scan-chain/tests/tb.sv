module tb;
  reg clk=0, reset=0, enable=0, scan_enable=0, scan_in=0;
  reg [7:0] data=0;
  wire [7:0] value;
  wire scan_out;
  reg [7:0] model=8'hxx;
  integer pattern, transactions=0;
  scan_chain dut(.*);
  always #5 clk=~clk;

  task automatic tick(
    input bit rst, shift, functional_enable, serial_in,
    input [7:0] operand
  );
    @(negedge clk);
    reset = rst;
    scan_enable = shift;
    enable = functional_enable;
    scan_in = serial_in;
    data = operand;
    @(posedge clk);
    if (!rst && scan_out !== model[7])
      $fatal(1,"serial bit at edge %0d: expected %b, observed %b", transactions, model[7], scan_out);
    if (rst) model = 0;
    else if (shift) model = {model[6:0], serial_in};
    else if (functional_enable) model = (model + operand) ^ 8'h5a;
    #1;
    if (value !== model || scan_out !== model[7])
      $fatal(1,"edge %0d expected value/scan=%h/%b, observed %h/%b",
             transactions, model, model[7], value, scan_out);
    transactions = transactions + 1;
  endtask

  task automatic shift_word(input [7:0] word_value);
    for (int bit_index=7; bit_index>=0; bit_index--)
      tick(0, 1, bit_index[0], word_value[bit_index], 8'h39);
  endtask

  initial begin
    tick(1, 0, 0, 0, 0);
    tick(0, 0, 1, 0, 8'hf9);
    tick(0, 0, 0, 1, 8'h31);
    shift_word(8'ha6);
    tick(1, 1, 1, 1, 8'hed);
    for (pattern=0; pattern<256; pattern++) begin
      shift_word(pattern[7:0]);
      tick(0, 0, 1, 1, 8'h35);
      shift_word(~pattern[7:0]);
      tick(0, 0, 0, 1, 8'hff);
    end
    $display("PASS: 256 scan words, capture and shift-out, enable priority, reset, and hold (%0d clocks)", transactions);
    $finish;
  end
endmodule
