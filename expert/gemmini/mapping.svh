// Fixed interface for the bank and row mapping. Return {row[11:0],bank[1:0]}.
function automatic logic [13:0] map_addr(input logic [13:0] logical_addr);
  return logical_addr;
endfunction
