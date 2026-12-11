module scenario #(parameter DEPTH=3)(output reg done=0);
  reg clk=0, reset=1, in_valid=0, out_ready=0;
  reg [7:0] in_data;
  wire in_ready,out_valid;
  wire [7:0] out_data;
  reg [7:0] expected [0:511];
  integer head=0, tail=0, t;
  fifo #(.DEPTH(DEPTH)) dut(.*);
  always #5 clk=~clk;
  initial begin
    @(negedge clk); reset=0;
    for (t=0;t<400;t=t+1) begin
      in_valid=t<390 && t%7!=2;
      out_ready=t%11>=4 || t>=390;
      in_data=(t*137)^93;
      @(posedge clk);
      if (out_valid !== (tail!=head)) $fatal(1,"valid D=%0d t=%0d",DEPTH,t);
      if (in_ready !== (tail-head<DEPTH || (tail!=head && out_ready)))
        $fatal(1,"ready D=%0d t=%0d",DEPTH,t);
      if (out_valid && out_data !== expected[head])
        $fatal(1,"data D=%0d t=%0d",DEPTH,t);
      if (out_valid && out_ready) head=head+1;
      if (in_valid && in_ready) begin
        expected[tail]=in_data;
        tail=tail+1;
      end
      @(negedge clk);
    end
    if (head!=tail) $fatal(1,"undrained FIFO");
    done=1;
  end
endmodule
module tb;
  wire a,b,c;
  scenario #(.DEPTH(1)) s1(a);
  scenario #(.DEPTH(3)) s3(b);
  scenario #(.DEPTH(4)) s4(c);
  initial begin wait(a && b && c); $finish; end
endmodule
