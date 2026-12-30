# Makefile — build CoreMark for the Rick-III SoC.
#
# Layout (everything CoreMark lives inside this folder or under third_party):
#   - the ORIGINAL EEMBC coremark sources (core_*.c, coremark.h) are kept
#     pristine in the third_party submodule verification/third_party/coremark;
#   - this folder holds ONLY the Rick-III port layer (core_portme.c/h,
#     ee_printf.c) plus this local build makefile.
#
# Usage (from verification/soc/software):
#   make -C cases/coremark [OUTPUT_DIR=path] [ITERATIONS=N]
#
# Outputs: <OUTPUT_DIR>/coremark.{elf,bin,hex,dump}

# === Toolchain & Config (mirrors the case Makefile) ===
TOOLCHAIN_PREFIX ?= mips-mti-elf-
CC      := $(TOOLCHAIN_PREFIX)gcc
OBJDUMP := $(TOOLCHAIN_PREFIX)objdump
OBJCOPY := $(TOOLCHAIN_PREFIX)objcopy
BIN2HEX ?= ../../../../../bin/bin2hex.py

OUTPUT_DIR ?= ./out
ENDIAN ?= EL

# This folder (verification/soc/software/cases/coremark): boot/uart/printf
# live in common (../../common), the pristine coremark source lives in the
# third_party submodule (../../../../third_party/coremark).
PORTME_DIR := .
COMMON_DIR := ../../common
LINKER_SCRIPT := ../../scripts/link.ld

# CoreMark core (third_party submodule, pristine) + local port.
COREMARK_DIR  := ../../../../third_party/coremark
COREMARK_CORE := core_list_join.c core_main.c core_matrix.c core_state.c core_util.c
COREMARK_SRCS := $(addprefix $(COREMARK_DIR)/,$(COREMARK_CORE)) \
                 $(PORTME_DIR)/core_portme.c $(PORTME_DIR)/ee_printf.c

# MIPS III, 64-bit ABI, soft-float, freestanding.  -msym32 + -G 0 as in
# the case Makefile.  ITERATIONS defaults to the validation run size.
CFLAGS  := -mips3 -$(ENDIAN) -msoft-float -mabi=64 -nostdlib -ffreestanding -O2 -g
CFLAGS  += -I$(COMMON_DIR) -fno-pic -mno-abicalls -msym32 -G 0
CFLAGS  += -I$(COREMARK_DIR) -I$(PORTME_DIR)
CFLAGS  += -DITERATIONS=$(if $(ITERATIONS),$(ITERATIONS),2000)
ASFLAGS := -mips3 -$(ENDIAN) -msoft-float -mabi=64 -I$(COMMON_DIR) -msym32

.DEFAULT_GOAL := coremark

$(OUTPUT_DIR):
	mkdir -p $(OUTPUT_DIR)

$(OUTPUT_DIR)/coremark.elf: $(COMMON_DIR)/boot.S $(COMMON_DIR)/uart.c $(COMMON_DIR)/printf.c $(COREMARK_SRCS) | $(OUTPUT_DIR)
	$(CC) $(ASFLAGS) -x assembler-with-cpp -c $(COMMON_DIR)/boot.S -o $(OUTPUT_DIR)/boot_coremark.o
	$(CC) $(CFLAGS)  -c $(COMMON_DIR)/uart.c    -o $(OUTPUT_DIR)/uart_coremark.o
	$(CC) $(CFLAGS)  -c $(COMMON_DIR)/printf.c  -o $(OUTPUT_DIR)/printf_coremark.o
	$(CC) $(CFLAGS) -c $(COREMARK_DIR)/core_list_join.c -o $(OUTPUT_DIR)/core_list_join.o
	$(CC) $(CFLAGS) -c $(COREMARK_DIR)/core_main.c      -o $(OUTPUT_DIR)/core_main.o
	$(CC) $(CFLAGS) -c $(COREMARK_DIR)/core_matrix.c    -o $(OUTPUT_DIR)/core_matrix.o
	$(CC) $(CFLAGS) -c $(COREMARK_DIR)/core_state.c     -o $(OUTPUT_DIR)/core_state.o
	$(CC) $(CFLAGS) -c $(COREMARK_DIR)/core_util.c      -o $(OUTPUT_DIR)/core_util.o
	$(CC) $(CFLAGS) -c $(PORTME_DIR)/core_portme.c      -o $(OUTPUT_DIR)/core_portme.o
	$(CC) $(CFLAGS) -c $(PORTME_DIR)/ee_printf.c        -o $(OUTPUT_DIR)/ee_printf.o
	$(CC) $(CFLAGS) -nostdlib -T $(LINKER_SCRIPT) -o $@ \
	    $(OUTPUT_DIR)/boot_coremark.o $(OUTPUT_DIR)/uart_coremark.o \
	    $(OUTPUT_DIR)/printf_coremark.o $(OUTPUT_DIR)/core_list_join.o \
	    $(OUTPUT_DIR)/core_main.o $(OUTPUT_DIR)/core_matrix.o \
	    $(OUTPUT_DIR)/core_state.o $(OUTPUT_DIR)/core_util.o \
	    $(OUTPUT_DIR)/core_portme.o $(OUTPUT_DIR)/ee_printf.o
	$(OBJDUMP) -d $@ > $(OUTPUT_DIR)/coremark.dump

$(OUTPUT_DIR)/coremark.bin: $(OUTPUT_DIR)/coremark.elf
	$(OBJCOPY) -O binary $< $@

$(OUTPUT_DIR)/coremark.hex: $(OUTPUT_DIR)/coremark.bin
	$(BIN2HEX) -o 0 $<

coremark: $(OUTPUT_DIR)/coremark.hex
	@echo "Built: $(OUTPUT_DIR)/coremark.{elf,bin,hex}"

.PHONY: coremark
