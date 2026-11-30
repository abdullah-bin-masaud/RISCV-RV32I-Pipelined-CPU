# RV32I 5-Stage Pipelined CPU (SystemVerilog)

[![cpu-tests](https://github.com/abdullah-bin-masaud/RISCV-RV32I-Pipelined-CPU/actions/workflows/ci.yml/badge.svg)](https://github.com/abdullah-bin-masaud/RISCV-RV32I-Pipelined-CPU/actions/workflows/ci.yml)
![ISA](https://img.shields.io/badge/ISA-RV32I-blue) ![HDL](https://img.shields.io/badge/HDL-SystemVerilog-orange)
![riscv-tests](https://img.shields.io/badge/riscv--tests-40%2F40%20pass-brightgreen) ![License](https://img.shields.io/badge/license-MIT-green)

A RISC-V processor written from scratch in synthesizable SystemVerilog: a classic **5-stage pipeline** with
**full data forwarding**, **load-use hazard detection** and **branch flushing**. It runs real C programs
compiled with clang and **passes all 40 applicable official `riscv-tests` (rv32ui)**. Every push is verified
in CI: build software, simulate, lint and synthesize.

## Results

| Check | Result |
|---|---|
| Official riscv-tests, rv32ui | **40 / 40 pass** ([report](docs/test_report.md)) |
| C programs (self-checking) | **6 / 6 pass**: Fibonacci (iterative + recursive), CRC-32, insertion sort, prime sieve, 8x8 matrix multiply, hello |
| CPI on C programs | **1.06 to 1.45** (ideal pipeline = 1.0; extra cycles are taken branches and load-use stalls) |
| Verilator lint (`-Wall`) | clean |
| Yosys synthesis, Xilinx 7-series (core) | **1,049 LUTs, 473 flip-flops, 76 CARRY4, 12 LUT-RAM** (register file) ([report](docs/synthesis_xc7.txt)) |

| Program | Cycles | Instructions | CPI | Output on the simulated UART |
|---|---|---|---|---|
| crc32 | 1,996 | 1,889 | 1.06 | `crc32 = 0x414fa339` |
| fibonacci | 35,861 | 29,241 | 1.23 | `fib_iter(30) = 832040`, `fib_rec(15) = 610` |
| sort | 14,192 | 10,231 | 1.39 | `sorted 64 signed values` |
| primes | 51,132 | 35,253 | 1.45 | `primes <= 2000: 303, largest 1999` |
| matmul | 98,043 | 76,448 | 1.28 | `trace(A*B) = 0x0000001a` |

## Architecture

```mermaid
flowchart LR
    IF["IF<br/>PC, fetch"] --> IFID[["IF/ID"]] --> ID["ID<br/>decode, imm,<br/>register read"] --> IDEX[["ID/EX"]]
    IDEX --> EX["EX<br/>ALU, branch compare,<br/>target address"] --> EXMEM[["EX/MEM"]] --> MEM["MEM<br/>load / store,<br/>byte lanes"] --> MEMWB[["MEM/WB"]] --> WB["WB<br/>register write"]
    EXMEM -. forward .-> EX
    MEMWB -. forward .-> EX
    EX -. "taken branch / jump:<br/>redirect PC, flush IF/ID + ID/EX" .-> IF
    IDEX -. "load-use: stall IF/ID,<br/>bubble into EX" .-> ID
```

| Hazard | How it is handled | Cost |
|---|---|---|
| ALU result needed by the next instruction | forwarding from EX/MEM and MEM/WB into EX (priority to the newest) | 0 cycles |
| Register written in WB and read in ID in the same cycle | write-through bypass inside the register file | 0 cycles |
| Load result needed by the next instruction | hazard unit stalls PC and IF/ID one cycle and inserts a bubble | 1 cycle |
| Taken branch, JAL, JALR | resolved in EX (static predict-not-taken); IF/ID and ID/EX are flushed | 2 cycles |
| Illegal instruction | decoded as no-op, raises `illegal_instr` (the testbench stops) | - |

Loads/stores support byte, half-word and word access with sign/zero extension (byte-lane write strobes).
FENCE, ECALL and EBREAK execute as no-ops (single hart, no CSRs).

### Source files
| File | What it does |
|---|---|
| `rtl/core.sv` | the pipeline: stage registers, forwarding, hazard detection, branch resolution, load/store alignment, cycle/instret counters |
| `rtl/decoder.sv` | instruction fields, immediates (I/S/B/U/J) and control signals |
| `rtl/alu.sv`, `rtl/regfile.sv` | ALU (10 operations) and 32x32 register file with write-through bypass |
| `rtl/soc.sv` | core + 64 KB dual-port RAM + memory-mapped I/O |
| `rtl/rv32i_defs.svh` | opcodes and control encodings |
| `sim/tb_soc.sv` | loads a program, prints UART output, reports PASS/FAIL, optional VCD waveform |
| `sw/` | linker script, start-up code, software multiply/divide, test environment for riscv-tests, C programs |
| `scripts/` | build software with clang/LLVM, run every image, write the report |

### Memory map
| Address | Register |
|---|---|
| `0x0000_0000` - `0x0000_FFFF` | RAM: code, data, stack (top of RAM) |
| `0x1000_0000` | UART_TX (write a character) |
| `0x1000_0004` | TOHOST (write 1 = pass, `(n << 1) \| 1` = test n failed) |
| `0x1000_0008` / `0x1000_000C` | CYCLE / INSTRET counters (read) |

## Run it
Tools (all free): Icarus Verilog, Verilator, clang + lld + llvm (RISC-V target), Python 3, optionally Yosys.
```bash
sudo apt install iverilog verilator clang lld llvm      # Ubuntu / WSL
make sw        # compile 40 riscv-tests + 6 C programs
make test      # simulate everything -> docs/test_report.md
make lint      # Verilator -Wall
make synth     # Yosys -> build/synth_core_xc7.txt   (or: make synth YOSYS=yowasp-yosys after pip install yowasp-yosys)
make wave PROG=fibonacci   # waveform in build/wave.vcd, open with GTKWave
```
Write your own program: put a `.c` file in `sw/programs/`, use `puts_()` / `print_uint()` from `soc.h`,
return 0 for pass, then `make sw test`.

## How it was verified
1. **Official compliance tests**: the rv32ui suite from
   [riscv-software-src/riscv-tests](https://github.com/riscv-software-src/riscv-tests) (BSD licence, vendored in
   `third_party/`) runs with a small custom environment (`sw/test_env/riscv_test.h`) that reports through TOHOST.
   These tests include back-to-back dependencies (`*_SRC1_BYPASS`, `*_DEST_BYPASS`), so forwarding and stalls
   are exercised in every combination. `fence_i` (needs Zifencei) and `ma_data` (misaligned access) are out of
   scope.
2. **Real programs**: C code compiled with `clang -march=rv32i -O2`, each checking its own answer
   (known CRC-32 of the "quick brown fox" string, prime count, matrix trace identity...).
3. **Static checks**: Verilator `-Wall` lint and a Yosys synthesis run on every push.

## Next steps
- M extension (hardware multiply/divide) and Zicsr counters
- Branch prediction (BTB + 2-bit counters) to cut the 2-cycle taken-branch penalty
- Synchronous block-RAM interface and FPGA bring-up with a real UART on a Basys3 / Arty board

## License
MIT for this project. `third_party/riscv-tests` keeps its original BSD licence.
