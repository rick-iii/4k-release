# Unified Makefile for Rick-III SoC software cases
#
# Usage: make <case_name> [OUTPUT_DIR=path] [-jN]
#
# Mirrors verification/rick-arch-tests/Makefile: each case is compiled
# into a per-output-dir image (no shared in-tree objects), so concurrent
# SLURM runSoC jobs never conflict.

# === Toolchain & Config ===
TOOLCHAIN_PREFIX ?= mips-mti-elf-
CC      := $(TOOLCHAIN_PREFIX)gcc
AS      := $(TOOLCHAIN_PREFIX)gcc
LD      := $(TOOLCHAIN_PREFIX)ld
OBJDUMP := $(TOOLCHAIN_PREFIX)objdump
OBJCOPY := $(TOOLCHAIN_PREFIX)objcopy

OUTPUT_DIR ?= ./out
ENDIAN ?= EL

COMMON_DIR   := common
CASES_DIR    := cases
LINKER_SCRIPT := scripts/link.ld

# MIPS III, 64-bit ABI, soft-float, freestanding (no libc/libgloss)
# -msym32: all symbols live in the low 32-bit kseg space; without it the
# toolchain materializes kseg1 symbol addresses with the %highest/%higher
# 64-bit sequence, which this linker fills incorrectly (HIGHER=1 for a
# 0xBFC00000 symbol), producing unmapped addresses.
# -G 0: disable GP-relative small-data accesses (dhrystone's 10 KB
# Arr_2_Glob[50][50] overflows the 16-bit GPREL16 range otherwise).
CFLAGS  := -mips3 -$(ENDIAN) -msoft-float -mabi=64 -nostdlib -ffreestanding -O2 -g
CFLAGS  += -I$(COMMON_DIR) -fno-pic -mno-abicalls -msym32 -G 0
ASFLAGS := -mips3 -$(ENDIAN) -msoft-float -mabi=64 -I$(COMMON_DIR) -msym32

CASE_NAMES := $(notdir $(basename $(wildcard $(CASES_DIR)/*/*.c)))
# CoreMark is built by its own local Makefile (cases/coremark/Makefile),
# which references the pristine source in third_party/coremark.  Exclude its
# port files from the generic single-case build.
CASE_NAMES := $(filter-out core_portme ee_printf,$(CASE_NAMES))

.DEFAULT_GOAL := help

# -----------------------------------------------------------------------
# Per-case image: <OUTPUT_DIR>/<case>.{elf,bin,hex,dump}
# Every case links the common sources (boot + uart + printf).
# boot.S provides the reset stub, the R4000 exception vectors (TLB
# refill @0xBFC00200, general @0xBFC00380), and the boot sequence
# (GPR/CP0/TLB init — modeled on MIPS Boot-MIPS).
# -----------------------------------------------------------------------
define BUILD_CASE
$(OUTPUT_DIR)/$1.elf: $(COMMON_DIR)/boot.S $(COMMON_DIR)/uart.c $(COMMON_DIR)/printf.c $(CASES_DIR)/$1/$1.c | $(OUTPUT_DIR)
	$(CC) $(ASFLAGS) -x assembler-with-cpp -c $(COMMON_DIR)/boot.S -o $(OUTPUT_DIR)/boot_$1.o
	$(CC) $(CFLAGS)  -c $(COMMON_DIR)/uart.c   -o $(OUTPUT_DIR)/uart_$1.o
	$(CC) $(CFLAGS)  -c $(COMMON_DIR)/printf.c -o $(OUTPUT_DIR)/printf_$1.o
	$(CC) $(CFLAGS)  -c $(CASES_DIR)/$1/$1.c  -o $(OUTPUT_DIR)/$1.o
	# Link via GCC (the driver passes -EL/-EB through to ld)
	$(CC) $(CFLAGS) -nostdlib -T $(LINKER_SCRIPT) -o $$@ \
	    $(OUTPUT_DIR)/boot_$1.o $(OUTPUT_DIR)/uart_$1.o $(OUTPUT_DIR)/printf_$1.o $(OUTPUT_DIR)/$1.o
	$(OBJDUMP) -d $$@ > $(OUTPUT_DIR)/$1.dump

$(OUTPUT_DIR)/$1.bin: $(OUTPUT_DIR)/$1.elf
	$(OBJCOPY) -O binary $$< $$@

$1: $(OUTPUT_DIR)/$1.bin
	@echo "Built: $(OUTPUT_DIR)/$1.bin"
endef

$(foreach c,$(CASE_NAMES),$(eval $(call BUILD_CASE,$c)))

$(OUTPUT_DIR):
	mkdir -p $(OUTPUT_DIR)

# CoreMark has its own local Makefile inside cases/coremark, referencing the
# pristine source in third_party/coremark (kept out of the generic per-case
# build above).  Forward `runSoC coremark` (make coremark OUTPUT_DIR=...) to it.
.PHONY: coremark
coremark:
	$(MAKE) -C $(CASES_DIR)/coremark OUTPUT_DIR=$(abspath $(OUTPUT_DIR)) $(if $(ITERATIONS),ITERATIONS=$(ITERATIONS))

# -----------------------------------------------------------------------
help:
	@echo "Rick-III SoC software cases: $(CASE_NAMES)"
	@echo ""
	@echo "Usage: make <case> [OUTPUT_DIR=path]"
	@echo "  hello      - smoke test (writes magic-address PASS)"
	@echo "  linux      - Linux kernel boot (placeholder)"
	@echo "  dhrystone  - Dhrystone benchmark (placeholder)"
	@echo "  coremark   - CoreMark benchmark (placeholder)"
	@echo ""
	@echo "Outputs per case: <OUTPUT_DIR>/<case>.{elf,bin,dump}"

.PHONY: help
