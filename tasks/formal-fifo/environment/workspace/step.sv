module step(input [1:0] count, n, input rd,
            input [3:0] x, y, head, tail, data,
            input offer, take, output init_ok, safe, preserved);
  wire current, successor;
  relation init(2'b0,2'b0,1'b0,x,y,head,tail,init_ok);
  relation before_step(count,n,rd,x,y,head,tail,current);
  wire pop = take && count != 0;
  wire ready = count < 2 || pop;
  wire push = offer && ready;
  wire wr = rd ^ count[0];
  wire [1:0] count2 = count + push - pop;
  wire [3:0] x2 = push && !wr ? data : x;
  wire [3:0] y2 = push && wr ? data : y;
  wire pop_q = take && n != 0;
  wire ready_q = n < 2 || pop_q;
  wire push_q = offer && ready_q;
  wire [1:0] n2 = n + push_q - pop_q;
  wire [3:0] h2 = push_q && (n == pop_q) ? data : pop_q ? tail : head;
  wire [3:0] t2 = push_q && (n != pop_q) ? data : tail;
  relation after_step(count2,n2,rd ^ pop,x2,y2,h2,t2,successor);
  assign preserved = !current || successor;
  assign safe = !current || (count <= 2 && n <= 2 && ready == ready_q &&
                ((count == 0) == (n == 0)) && (count == 0 || (rd ? y : x) == head));
endmodule
