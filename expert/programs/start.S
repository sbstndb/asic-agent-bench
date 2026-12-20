.section .text.init,"ax"
.global _start
_start:
  li sp,0x20000
  li a0,0
  li a1,0
  call main
  li a1,0x20000
  sw a0,0(a1)
  j .
