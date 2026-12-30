/* scripts/link.ld — Rick III boot layout with separate exception sections */
ENTRY(_start)

MEMORY {
    boot : ORIGIN = 0xBFC00000, LENGTH = 4M
}

SECTIONS {
    . = 0xBFC00000;

    /* Boot code at 0xBFC00000 (reset vector only).
       Must NOT extend past 0x200 (TLB refill vector). */
    .text.boot : {
        *(.text.boot)
    } > boot

    /* TLB refill vector at 0xBFC00200 (BEV=1, offset 0x000) — R4000
       Table 5-11/5-12.  Explicit address required because GNU ld MEMORY
       region cursor may not honor `. = addr`. */
    .text.exception_refill 0xBFC00200 : {
        *(.text.exception_refill)
    } > boot

    /* General Exception at 0xBFC00380 (BEV=1, offset 0x180) */
    .text.exception_general 0xBFC00380 : {
        *(.text.exception_general)
    } > boot

    /* Rest of code (includes PASS/FAIL labels) */
    .text : {
        *(.text)
    } > boot

    .rodata : { *(.rodata) } > boot
    .data   : { *(.data)   } > boot
    .bss    : { *(.bss)    } > boot
}
