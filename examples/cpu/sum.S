.option norvc
.text
.globl _start
_start:
    addi x1, x0, 256
    addi x2, x0, 3
    addi x3, x0, 0
loop:
    lw x4, 0(x1)
    add x3, x3, x4
    addi x1, x1, 4
    addi x2, x2, -1
    bne x2, x0, loop
    sw x3, 512(x0)
stop:
    jal x0, stop
.org 256
.word 11, -7, 23
