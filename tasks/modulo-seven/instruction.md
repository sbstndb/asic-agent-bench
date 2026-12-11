# Fix the modulo-7 counter

Fix counter.v without changing its interface. On each enabled rising edge,
increment the output modulo 7. A synchronous active-high reset sets the
output to zero and wins over enable. A disabled cycle holds its value.
