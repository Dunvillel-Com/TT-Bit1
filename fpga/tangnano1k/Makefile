# Tang Nano 1K (GW1NZ-LV1QN48C6/I5) build + sim flow using the open-source toolchain
# (OSS CAD Suite: yosys, nextpnr-himbaechel, gowin_pack, openFPGALoader, iverilog).
# On Windows run it from the OSS CAD Suite shell or WSL.
#
#   make sim                       # unit test: CPU vs golden model (iverilog)
#   make bit                       # synth + place&route + pack the built-in demo -> build/top.fs
#   make bit PROGRAM=../../asm/blink.asm # same, but with your assembly program in the ROM
#   make prog                      # flash to the board (SRAM, lost at power-off)
#   make flash                     # flash to the board's flash (persistent)
#   make clean

PROGRAM  ?=
CPU      := ../../src/cpu_1bit.sv
ASMDIR   := ../../asm
ASM      := ../../tools/asm.py
DEVICE   := GW1NZ-LV1QN48C6/I5
FAMILY   := GW1NZ-1
SLOW     ?= 1

ifeq ($(PROGRAM),)
TOPSRC   := top.sv
HEX      :=
else
NAME     := $(basename $(notdir $(PROGRAM)))
HEX      := build/$(NAME).hex
TOPSRC   := build/top_prog.sv
endif

.PHONY: all sim bit prog flash clean lint
all: bit

build:
	mkdir -p build

build/%.hex: $(ASMDIR)/%.asm $(ASM) | build
	python3 $(ASM) $< -o $@

# top.sv with the ROM-image path filled in (keeps top.sv itself untouched)
build/top_prog.sv: top.sv $(HEX) | build
	sed 's|`define PROGRAM_DEFAULT "none"|`define PROGRAM_DEFAULT "$(HEX)"|; s|parameter bit SLOW_CLOCK = [01]|parameter bit SLOW_CLOCK = $(SLOW)|' top.sv > $@

build/top.json: $(TOPSRC) $(CPU) | build
	yosys -q -l build/yosys.log -p "read_verilog -sv $(TOPSRC) $(CPU); synth_gowin -top top -json $@"

build/top_pnr.json: build/top.json pins.cst
	nextpnr-himbaechel --device $(DEVICE) --vopt family=$(FAMILY) --vopt cst=pins.cst \
	  --json build/top.json --write $@ --freq 27 2>&1 | tee build/nextpnr.log | grep -E "ERROR|Max frequency|LUT4:|DFF:|BSRAM:"

build/top.fs: build/top_pnr.json
	gowin_pack -d $(FAMILY) -o $@ $<

bit: build/top.fs
	@echo "bitstream: build/top.fs"

prog: build/top.fs
	openFPGALoader -b tangnano1k $<

flash: build/top.fs
	openFPGALoader -b tangnano1k -f $<

# ---- simulation -------------------------------------------------------------
sim/selftest.hex sim/selftest.exp: $(ASMDIR)/selftest.asm $(ASM)
	python3 $(ASM) $(ASMDIR)/selftest.asm -o sim/selftest.hex --trace sim/selftest.exp --inp 0x155

sim: sim/selftest.hex
	iverilog -g2012 -o sim/tb.vvp sim/tb_cpu.sv $(CPU)
	vvp sim/tb.vvp

lint:
	verilator --lint-only -Wall -Wno-fatal -Wno-DECLFILENAME top.sv $(CPU) sim/gowin_sim.v --top-module top

clean:
	rm -rf build sim/*.vvp
