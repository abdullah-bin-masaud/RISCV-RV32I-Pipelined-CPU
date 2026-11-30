// Minimal test environment for running the official riscv-tests (rv32ui) on this core.
// Replaces riscv-tests/env/p: no CSRs or traps are needed; results are reported through TOHOST (0x1000_0004).
#ifndef RISCV_TEST_H
#define RISCV_TEST_H

#define RVTEST_RV32U .macro init; .endm
#define RVTEST_RV64U RVTEST_RV32U
#define TESTNUM gp

#define RVTEST_CODE_BEGIN        \
        .section .text.init;     \
        .align  2;               \
        .globl _start;           \
_start:                          \
        init;

#define RVTEST_CODE_END unimp

#define RVTEST_PASS              \
        fence;                   \
        li a0, 1;                \
        li t6, 0x10000004;       \
        sw a0, 0(t6);            \
1:      j 1b;

#define RVTEST_FAIL              \
        fence;                   \
        slli a0, TESTNUM, 1;     \
        ori a0, a0, 1;           \
        li t6, 0x10000004;       \
        sw a0, 0(t6);            \
2:      j 2b;

#define EXTRA_DATA
#define RVTEST_DATA_BEGIN EXTRA_DATA .align 4; .global begin_signature; begin_signature:
#define RVTEST_DATA_END .align 4; .global end_signature; end_signature:

#endif
