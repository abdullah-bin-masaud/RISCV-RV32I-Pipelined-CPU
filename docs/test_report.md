# Simulation report

Simulator: Icarus Verilog. **40/40 official rv32ui tests pass**, 6/6 C programs pass.

## C programs

| Program | Result | Cycles | Instructions | CPI | Console output |
|---|---|---|---|---|---|
| crc32 | PASS | 1,996 | 1,889 | 1.06 | crc32 = 0x414fa339 / crc32 OK |
| fibonacci | PASS | 35,861 | 29,241 | 1.23 | fib_iter(30) = 832040 / fib_rec(15)  = 610 / fibonacci OK |
| hello | PASS | 4,597 | 3,945 | 1.17 | Hello from a 5-stage pipelined RV32I CPU! / cycles: 101, instructions retired: 94 |
| matmul | PASS | 98,043 | 76,448 | 1.28 | trace(A*B) = 0x0000001a / matmul OK |
| primes | PASS | 51,132 | 35,253 | 1.45 | primes <= 2000: 303, largest 1999 / primes OK |
| sort | PASS | 14,192 | 10,231 | 1.39 | sorted 64 signed values, min = 0xffc202a2, max = 0x00bc5969 / sort OK |

## riscv-tests (rv32ui)

| Test | Result | Test | Result | Test | Result |
|---|---|---|---|---|---|
| add | PASS | addi | PASS | and | PASS |
| andi | PASS | auipc | PASS | beq | PASS |
| bge | PASS | bgeu | PASS | blt | PASS |
| bltu | PASS | bne | PASS | jal | PASS |
| jalr | PASS | lb | PASS | lbu | PASS |
| ld_st | PASS | lh | PASS | lhu | PASS |
| lui | PASS | lw | PASS | or | PASS |
| ori | PASS | sb | PASS | sh | PASS |
| simple | PASS | sll | PASS | slli | PASS |
| slt | PASS | slti | PASS | sltiu | PASS |
| sltu | PASS | sra | PASS | srai | PASS |
| srl | PASS | srli | PASS | st_ld | PASS |
| sub | PASS | sw | PASS | xor | PASS |
| xori | PASS |
