.option norvc
.text
.globl _start
_start:
    addi x1, x0, -1
    addi x2, x0, 170
    and x3, x1, x2
    xor x4, x3, x1
    or x5, x3, x4
    sub x6, x5, x1
    addi x0, x0, 99
    beq x6, x0, taken
    sw x1, 512(x0)
taken:
    jal x7, target
    sw x1, 512(x0)
target:
    bne x6, x0, bad
    sw x7, 256(x0)
    lw x8, 256(x0)
    lw x0, 256(x0)
    add x9, x8, x0
    sw x9, 512(x0)
stop:
    jal x0, stop
bad:
    sw x5, 512(x0)
    jal x0, stop
