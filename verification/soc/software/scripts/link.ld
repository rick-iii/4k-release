/* scripts/link.ld — Rick-III SoC software layout (Boot-MIPS style).
 *
 * Memory model (real-hardware pattern):
 *   - PA 0x1FC00000  boot ROM (boot RAM) 1 MB   — kseg1 VA 0xBFC00000
 *     (reset vector @0xBFC00000; the tb loads the whole image here via
 *     +MEM_INIT_FILE).  kseg1 is ALWAYS uncached.
 *   - PA 0x00000000  main RAM 16 MB             — kseg0 VA 0x80000000
 *     (cached at runtime; Config.K0 is set to 3 by the boot stub).
 *
 * The image is loaded into the boot ROM; the boot stub (running uncached
 * from kseg1) copies the application (.text/.rodata/.data) from the ROM
 * into the main RAM and jumps to it there.  Hence:
 *   - Boot code + exception vectors: run address == load address == 0xBFC00000 (ROM).
 *   - Application code + data: run address in RAM (0x80000000, cached), load address in
 *     the ROM right after the boot code (the `AT()` load addresses).
 *   - .bss: run address in RAM, NOLOAD (zeroed by the boot stub).
 *
 * objcopy -O binary lays the flat .bin out by load address, so the whole image
 * packs contiguously into the boot ROM from offset 0 (reset vector).
 * The boot stub copies ROM->RAM using the _f*_rom / _f*_ram symbols.
 *
 * Exception vectors (R4000, BEV=1): 0xBFC00200 (TLB refill) and
 * 0xBFC00380 (general) — the reset stub must not extend past 0xBFC00200.
 * See common/boot.S — these sections must be present so an unexpected
 * exception does not vector into compiled C code.
 */
ENTRY(_start)

SECTIONS {
    . = 0xBFC00000;

    /* Reset stub at 0xBFC00000 (must not extend past the TLB refill
       vector at 0xBFC00200).  run address == load address == ROM (runs uncached). */
    .text.boot : {
        *(.text.boot)
    }

    /* TLB refill vector at 0xBFC00200 (BEV=1, offset 0x000) — R4000
       Table 5-11/5-12.  Explicit address required because GNU ld MEMORY
       region cursor may not honor `. = addr`. */
    .text.exception_refill 0xBFC00200 : {
        *(.text.exception_refill)
    }

    /* General Exception at 0xBFC00380 (BEV=1, offset 0x180) */
    .text.exception_general 0xBFC00380 : {
        *(.text.exception_general)
    }

    /* Exception handlers, UART/printf helpers and report strings stay in
       the ROM (kseg1, uncached): the vectors branch to them by 26-bit
       `j` (same 0xBFC 256 MB region), and they must work even before the
       app is copied to RAM (a fatal fault during boot must still print). */
    .text.rom : {
        *(.text.rom)
        *(.rodata.rom)
        . = ALIGN(16);
    }

    /* ROM load address of the application (after the boot code). */
    _bootrom_end = .;

    /* ---- Application: runs in RAM (cached), loaded from the ROM ---- */

    /* Code and read-only data.  Runs at 0x80000000 -> PA 0x00000000 (main
       RAM, cached once K0=3). */
    .text 0x80000000 : AT(_bootrom_end) {
        _ftext_ram = ABSOLUTE(.);   /* copy destination (RAM) */
        *(.text)
        *(.text.*)
        . = ALIGN(16);
        _etext_ram = ABSOLUTE(.);
    }
    _ftext_rom = LOADADDR(.text);   /* copy source (ROM, kseg1) */

    /* Initialized data (dhrystone globals, etc.). */
    .rodata : AT(LOADADDR(.text) + SIZEOF(.text)) {
        _frodata_ram = ABSOLUTE(.);
        *(.rodata)
        *(.rodata.*)
        . = ALIGN(16);
        _erodata_ram = ABSOLUTE(.);
    }
    _frodata_rom = LOADADDR(.rodata);

    .data : AT(LOADADDR(.rodata) + SIZEOF(.rodata)) {
        _fdata_ram = ABSOLUTE(.);
        *(.data)
        *(.data.*)
        *(.sdata)
        . = ALIGN(16);
        _edata_ram = ABSOLUTE(.);
    }
    _fdata_rom = LOADADDR(.data);

    /* Uninitialized data — NOLOAD: no ROM image bytes; zeroed by boot. */
    .sbss (NOLOAD) : {
        *(.sbss)
    }
    .bss (NOLOAD) : {
        _fbss_ram = ABSOLUTE(.);
        *(.bss)
        *(COMMON)
        _ebss_ram = ABSOLUTE(.);
    }

    /DISCARD/ : {
        *(.reginfo)
        *(.MIPS.abiflags)
        *(.MIPS.options)
        *(.gnu.attributes)
    }
}
