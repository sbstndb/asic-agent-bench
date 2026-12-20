.option norvc
.text
.globl _start
_start:
    addi x31, x0, 1664
    addi x30, x0, -37
    sw x30, -128(x31)
    lw x29, -128(x31)
    sw x29, 512(x0)
stop:
    jal x0, stop
