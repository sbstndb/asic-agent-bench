module tb;
  reg clk=0, reset=1, req=0, write=0, inject=0, scrub_enable=0;
  reg [1:0] addr=0;
  reg [7:0] wdata=0;
  reg [12:0] mask=0;
  wire rsp,corrected,uncorrectable;
  wire [7:0] rdata;
  integer i,j,d;
  sram_ecc dut(.*);
  always #5 clk=~clk;

  task automatic operation(input [1:0] row, input [1:0] op,
                           input [7:0] value, input [12:0] faults);
    begin
      @(negedge clk);
      req=op!=0; addr=row; write=op==1; inject=op==2;
      wdata=value; mask=faults;
      @(posedge clk); #1;
      if (op!=3 && {rsp,corrected,uncorrectable} !== 0)
        $fatal(1,"flags during non-read");
    end
  endtask
  task automatic check_read(input [1:0] row, input [7:0] value,
                            input single_error, input double_error);
    begin
      operation(row,3,0,0);
      if ({rsp,corrected,uncorrectable} !== {1'b1,single_error,double_error})
        $fatal(1,"row %0d wrong ECC flags",row);
      if (!double_error && rdata !== value) $fatal(1,"row %0d wrong data",row);
    end
  endtask

  initial begin
    @(negedge clk); reset=0;
    for (d=0;d<32;d=d+1)
      for (i=0;i<13;i=i+1) begin
        operation(d%4,1,d*23,0);
        operation(d%4,2,0,13'b1<<i);
        check_read(d%4,d*23,1,0);
        check_read(d%4,d*23,1,0);
      end
    for (i=0;i<13;i=i+1)
      for (j=i+1;j<13;j=j+1) begin
        operation(3,1,8'hda,0);
        operation(3,2,0,(13'b1<<i)|(13'b1<<j));
        check_read(3,8'hda,0,1);
      end
    operation(0,1,8'h13,0);
    operation(0,2,0,13'h10);
    operation(1,1,8'ha5,0);
    operation(1,2,0,13'h04);
    operation(2,1,8'h89,0);
    operation(2,2,0,13'h03);
    scrub_enable=1;
    operation(0,1,8'hba,0);
    for (i=0;i<4;i=i+1) operation(0,0,0,0);
    check_read(0,8'hba,0,0);
    check_read(1,8'ha5,0,0);
    check_read(2,8'h89,0,1);
    $finish;
  end
endmodule
