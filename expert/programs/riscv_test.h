#pragma once
#define RVTEST_RV32U
#define TESTNUM gp
#ifdef __riscv_compressed
// Keep the upstream RVC test aligned so its page-crossing case is genuine.
.section .boot,"ax"
j _start
#endif
#define RVTEST_CODE_BEGIN .section .text.init,"ax"; .global _start; _start:
#define RVTEST_CODE_END
#define RVTEST_DATA_BEGIN .balign 16
#define RVTEST_DATA_END
#define RVTEST_PASS li a0,0; li a1,0x20000; sw a0,0(a1); j .
#define RVTEST_FAIL li a0,1; li a1,0x20000; sw a0,0(a1); j .
