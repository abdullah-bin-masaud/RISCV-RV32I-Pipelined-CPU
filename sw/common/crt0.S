# C runtime start-up: set the stack, clear .bss, call main, report main's return value to TOHOST.
    .section .text.init
    .globl _start
_start:
    la   sp, __stack_top
    la   t0, __bss_start
    la   t1, __bss_end
1:  bgeu t0, t1, 2f
    sw   zero, 0(t0)
    addi t0, t0, 4
    j    1b
2:  call main
    # return 0 -> TOHOST = 1 (pass), return n -> TOHOST = (n << 1) | 1
    li   t0, 1
    beqz a0, 3f
    slli a0, a0, 1
    ori  t0, a0, 1
3:  li   t1, 0x10000004
    sw   t0, 0(t1)
4:  j    4b
