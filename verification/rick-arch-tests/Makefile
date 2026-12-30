# Rick-III arch test build
#
# Every case folder under arch/ is self-contained and pre-configured: the
# case source <case>/<case>.S and the case-local kernel <case>/kernel/*.S
# already encode the case's whole configuration (caches, TLB, endianness,
# mode, FPU — see the header of each case source).  A build therefore needs
# no feature flags:
#
#     make <case_name> [OUTPUT_DIR=dir] [ENDIAN=EL|BE] [-jN]
#
# ENDIAN selects the assembler/linker endianness (-EL/-EB) and must match
# the case's arch/<case>/test_config (doTests passes both to the build and
# to the simulator).  A case name containing "+32" is assembled and linked
# with the o32 ABI on the same mips3 ISA — the exact combination the
# r4000 32-bit Linux kernel uses (CONFIG_32BIT).  All other cases keep the
# default n64 ABI.

TOOLCHAIN_PREFIX ?= mips-mti-elf-
CC      := $(TOOLCHAIN_PREFIX)gcc
OBJDUMP := $(TOOLCHAIN_PREFIX)objdump
OBJCOPY := $(TOOLCHAIN_PREFIX)objcopy

OUTPUT_DIR ?= ./out
ENDIAN ?= EL

ARCH_DIR      := arch
LINKER_SCRIPT := scripts/link.ld

CFLAGS_ASM := -mips3 -$(ENDIAN) -msoft-float
ASMFLAGS   := -x assembler-with-cpp -mips3 -$(ENDIAN) -msoft-float -c $(CFLAGS_ASM)

case_abi = $(if $(findstring +32,$1),32,64)

# Kernel objects linked into every case, in link order (boot must come
# first: it carries the reset entry point).
KERNEL_SRCS := boot exception_handler cache_init mmu_init

CASE_SOURCES := $(wildcard $(ARCH_DIR)/*/*.S)
CASE_NAMES   := $(notdir $(patsubst %/%.S,%,$(CASE_SOURCES)))

.DEFAULT_GOAL := help

help:
	@echo "Rick-III arch test build"
	@echo "--------------------------------------------------"
	@echo "Available test cases:"
	@printf '  %s\n' $(CASE_NAMES)
	@echo ""
	@echo "Usage:"
	@echo "  make <case_name> [OUTPUT_DIR=path] [ENDIAN=EL|BE] [-jN]"
	@echo "  make clean"

%:
	$(call build_case,$@)

.PHONY: help clean $(CASE_NAMES)

define build_case
	$(eval CASE_NAME := $1)
	$(eval CASE_DIR  := $(ARCH_DIR)/$(CASE_NAME))
	$(eval ABI       := $(call case_abi,$1))
	$(eval ABI_FLAG  := -mabi=$(ABI))
	$(eval ABI_DEF   := -DABI_$(ABI))   # -DABI_32 for +32 builds / -DABI_64 for n64
	$(eval KO        := $(OUTPUT_DIR)/$(CASE_NAME)/kernel)
	$(eval KOBJS     := $(KO)/boot.o $(KO)/exception_handler.o $(KO)/cache_init.o $(KO)/mmu_init.o)
	$(eval OBJ       := $(OUTPUT_DIR)/$(CASE_NAME)/$(CASE_NAME).o)
	$(eval ELF       := $(OUTPUT_DIR)/$(CASE_NAME)/$(CASE_NAME).elf)
	$(eval BIN       := $(OUTPUT_DIR)/$(CASE_NAME).bin)
	$(eval ASM       := $(OUTPUT_DIR)/$(CASE_NAME)/$(CASE_NAME).asm)
	$(eval SRC_COPY  := $(OUTPUT_DIR)/$(CASE_NAME)/$(CASE_NAME).S)

	@test -f $(CASE_DIR)/$(CASE_NAME).S || { echo "ERROR: no such case: $(CASE_NAME)"; exit 1; }
	@mkdir -p $(OUTPUT_DIR)/$(CASE_NAME) $(KO)

	@for s in $(KERNEL_SRCS); do \
	    $(CC) -x assembler-with-cpp -c -mips3 -$(ENDIAN) -msoft-float -mabi=$(ABI) \
	          -I$(CASE_DIR)/kernel -o $(KO)/$$s.o $(CASE_DIR)/kernel/$$s.S || exit 1; \
	done

	$(CC) $(ASMFLAGS) $(ABI_FLAG) $(ABI_DEF) -I$(CASE_DIR) -I$(CASE_DIR)/kernel -o $(OBJ) $(CASE_DIR)/$(CASE_NAME).S

	$(CC) $(CFLAGS_ASM) $(ABI_FLAG) -nostdlib -T $(LINKER_SCRIPT) \
		-o $(ELF) \
		$(KOBJS) $(OBJ)

	$(OBJDUMP) -d -S $(ELF) > $(ASM)

	$(OBJCOPY) -O binary $(ELF) $(BIN)

	cp $(CASE_DIR)/$(CASE_NAME).S $(SRC_COPY)

	@echo "Built '$(CASE_NAME)' (mabi=$(ABI), endian=$(ENDIAN)) in $(OUTPUT_DIR)/$(CASE_NAME)"
endef

clean:
	rm -rf $(OUTPUT_DIR)
	@echo "Cleaned."
