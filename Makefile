# make sw      compile riscv-tests + C programs (clang/LLVM)
# make test    simulate everything with Icarus Verilog, write docs/test_report.md
# make lint    Verilator lint (-Wall)
# make synth   Yosys synthesis for Xilinx 7-series (resource report in build/)
# make wave PROG=hello   run one program and dump build/wave.vcd
RTL := rtl/alu.sv rtl/regfile.sv rtl/decoder.sv rtl/core.sv rtl/soc.sv
YOSYS ?= yosys
PROG ?= hello

.PHONY: sw test lint synth wave all
all: sw test lint

sw:
	python3 scripts/build_sw.py

test:
	python3 scripts/run_tests.py

lint:
	verilator --lint-only -Wall -Irtl -Wno-DECLFILENAME -Wno-UNUSEDSIGNAL -Wno-UNUSEDPARAM --top-module soc $(RTL)

synth:
	mkdir -p build
	$(YOSYS) -q -p "read_verilog -sv -I rtl rtl/alu.sv rtl/regfile.sv rtl/decoder.sv rtl/core.sv; \
	  synth_xilinx -top core -family xc7; tee -o build/synth_core_xc7.txt stat"
	tail -25 build/synth_core_xc7.txt

wave:
	iverilog -g2012 -Irtl -o build/sim.vvp $(RTL) sim/tb_soc.sv
	vvp -n build/sim.vvp +hex=build/programs/$(PROG).hex +vcd
