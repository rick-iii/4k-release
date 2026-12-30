// common/boot.S — Rick-III SoC reset stub, boot sequence, and exception
// vectors (R4000/MIPS III).
//
// Boot sequence modeled on MIPS Boot-MIPS common/ (init_gpr, init_cp0,
// init_tlb, change_k0_cca, copy_c2_ram — Copyright (c) 2007-2020, MIPS
// Tech, LLC, BSD-3-Clause; https://github.com/MIPS/Boot-MIPS), adapted
// to the MIPS III ISA: the Boot-MIPS sources use MIPS32r2/r6-only
// instructions (ext/ehb/CONFIG1), so the SEQUENCE is reused but every
// instruction is MIPS III compatible.
//
// Boot flow (real-hardware pattern — boot ROM + code copy):
//   1. Reset at 0xBFC00000 (kseg1, UNCACHED boot ROM): init GPRs, CP0
//      Status (BEV=1, kernel mode), TLB.
//   2. change_k0_cca: set Config.K0 = 3 (both caches cacheable — R4000
//      kseg1 — Boot-MIPS: "The changing of Kernel mode cacheability
//      must be done from KSEG1" (never from a kseg0 stream whose
//      cacheability flips underneath it).
//   3. Copy the application (.text/.rodata/.data) from the boot ROM
//      (kseg1) into the main RAM (kseg1 alias — uncached stores so the
//      copy goes straight to memory, no dcache pollution) and zero
//      .bss — the linker script's AT() load addresses + the
//      _f*_rom/_f*_ram symbols record the ROM→RAM transitions.
//   4. Jump to main at 0x80000000 (kseg0, CACHED) — register jump, since
//      kseg1 0xBFC... and kseg0 0x800... are different 256 MB regions.
//
// Layout (BEV=1):
//   0xBFC00000  reset vector (this stub)  — kseg1, UNCACHED (ROM)
//   0xBFC00200  TLB refill vector (offset 0x000, EXL=0)
//   0xBFC00380  general exception vector (offset 0x180)
// The linker script places the .text.exception_* and .text.rom sections
// at these addresses; the app sections (run at 0x80000000 in the main
// RAM) are copied to RAM by this stub.
//
// This file is part of the SoC verification framework.  It is intentionally
// independent of verification/rick-arch-tests (whose boot.S/exception_handler.S
// are wired to the arch-test harness — expectation flags, counters, FAIL
// jumps).  The SoC cases (hello, dhrystone, ...) link this file instead.

.section .text.boot, "ax", @progbits
.org 0x0000
.global _start
.ent _start
_start:
    // ============================================================
    // Boot sequence (order per Boot-MIPS: GPRs → CP0 → TLB → K0 → copy)
    // ============================================================

    // --- GPR initialization (Boot-MIPS init_gpr pattern) ---
    // Fill every GPR with a distinctive pattern so a missed register
    // write is visible in traces/waveforms.  $0 is hardwired; $31 (ra)
    // is skipped (set by the jump to main below).  $1 (at) is
    // deliberately written with the pattern via dli — disable the
    // assembler's $at guard so the synthetic dli expansion
    // (lui/ori/dsll/ori via $at) is silent.
    .set    noat
    dli     $1, 0xdeadbeefdeadbeef
    daddu   $2, $0, $1
    daddu   $3, $0, $1
    daddu   $4, $0, $1
    daddu   $5, $0, $1
    daddu   $6, $0, $1
    daddu   $7, $0, $1
    daddu   $8, $0, $1
    daddu   $9, $0, $1
    daddu   $10, $0, $1
    daddu   $11, $0, $1
    daddu   $12, $0, $1
    daddu   $13, $0, $1
    daddu   $14, $0, $1
    daddu   $15, $0, $1
    daddu   $16, $0, $1
    daddu   $17, $0, $1
    daddu   $18, $0, $1
    daddu   $19, $0, $1
    daddu   $20, $0, $1
    daddu   $21, $0, $1
    daddu   $22, $0, $1
    daddu   $23, $0, $1
    daddu   $24, $0, $1
    daddu   $25, $0, $1
    daddu   $26, $0, $1
    daddu   $27, $0, $1
    daddu   $28, $0, $1
    daddu   $29, $0, $1
    daddu   $30, $0, $1
    .set    at
    // (ra = $31 left alone; set before the jump to main below)

    // --- CP0 Status init (Boot-MIPS init_cp0 pattern, MIPS III subset) ---
    // BEV=1 (bit 22) so exception vectors live at 0xBFC00200/0xBFC00380;
    // clear KSU/ERL/EXL/IEc (bits [5:0]) to run in kernel mode with
    // interrupts disabled.
    mfc0    $k0, $12            // C0_STATUS
    nop
    dli     $k1, 0x00400000     // BEV
    or      $k0, $k0, $k1
    dli     $k1, -64            // 0xFFFFFFFFFFFFFFC0: clear bits [5:0]
    and     $k0, $k0, $k1
    mtc0    $k0, $12
    nop
    nop

    // Clear Cause (IV/WP/interrupt bits) and Compare (timer).
    mtc0    $zero, $13          // C0_CAUSE
    dmtc0   $zero, $11          // C0_COMPARE
    nop

    // --- Stack (kseg0, cached, PA 0x00800000 — main RAM) ---
    // Set before K0=3: the stack is only USED after main is reached
    // (cached by then).  The address is a kseg0 literal, not a link
    // symbol, so it needs no copy.
    dli     $sp, 0x80800000

    // --- TLB init (Boot-MIPS init_tlb pattern, MIPS III subset) ---
    // Invalidate every TLB entry: EntryLo0/1 = 0, PageMask = 0, then
    // walk Index with TLBWI.  The Rick III RTL implements a single-entry
    // TLB (see rick-arch kernel/mmu_init.S); TLBWI is accepted and the
    // entry is cleared.
    mtc0    $zero, $2           // C0_ENTRYLO0
    mtc0    $zero, $3           // C0_ENTRYLO1
    mtc0    $zero, $5           // C0_PAGEMASK
    mtc0    $zero, $6           // C0_WIRED
    dli     $t0, 0x80000000     // VPN for the sweep

    // Clear the (single) TLB entry.  A loop is kept for R4000-style
    // multi-entry cores; the single-entry RTL executes one iteration.
    li      $t1, 48             // entries (Config1.MMU present → 48+1)
1:
    daddiu  $t1, $t1, -1
    mtc0    $t1, $0             // C0_INDEX
    mtc0    $t0, $10            // C0_ENTRYHI
    nop
    nop
    tlbwi
    daddiu  $t0, $t0, 0x2000    // next 8K-aligned VA (avoid aliasing)
    bgtz    $t1, 1b
    nop

    // ============================================================
    // change_k0_cca (Boot-MIPS): set Config.K0 = 3 (cacheable).
    // Config.K0 resets to 2 (uncached).  R4000 Table 4-6: K0=2 is the
    // ONLY uncached value and K0=3 is cacheable noncoherent; K0=1 is
    // RESERVED — the I-cache and D-cache enable/disable TOGETHER, there
    // is no icache-only mode.  Executed here in KSEG1 (always uncached),
    // so the current instruction stream is unaffected — the transition
    // only takes effect when the copy loop below jumps into kseg0.
    // The icache auto-invalidates on the bypass→non-bypass transition;
    // the cache tags are zero-initialized (all lines invalid) at sim
    // start, so there is nothing stale to hit.
    // ============================================================
    mfc0    $k0, $16            // C0_CONFIG
    nop
    li      $k1, -4             // 0xFFFFFFFFFFFFFFFC: clear K0[1:0]
    and     $k0, $k0, $k1
    ori     $k0, $k0, 0x3       // K0 = 3 (cacheable noncoherent)
    mtc0    $k0, $16
    nop
    nop

    // ============================================================
    // Copy the application from the boot ROM to the main RAM
    // (Boot-MIPS copy_c2_ram pattern).
    // Source: the ROM symbols (_ftext_rom — a 0xBFC kseg1 ROM
    // address).  Dest: the RAM symbols (_ftext_ram — 0x80000000)
    // converted to their kseg1 aliases (+0x20000000, bit 29) so the
    // loads/stores are UNCACHED and write straight into RAM — the
    // dcache is not polluted with copy lines before the app runs.
    // The .text/.rodata/.data sections are RAM-contiguous and
    // ROM-contiguous (the linker script chains the AT() load
    // addresses), so one loop copies all three.
    // ============================================================
    la      $t0, _ftext_rom         // copy source (ROM, kseg1)
    la      $t1, _ftext_ram         // copy dest (main RAM, kseg0)
    li      $t2, 0x20000000
    or      $t1, $t1, $t2           // dest kseg1 alias (uncached store)
    la      $t3, _edata_ram         // end of initialized data (main RAM)
    or      $t3, $t3, $t2           // end kseg1 alias
1:
    ld      $t8, 0($t0)
    sd      $t8, 0($t1)
    daddiu  $t0, $t0, 8
    daddiu  $t1, $t1, 8
    blt     $t1, $t3, 1b
    nop

    // --- Zero .bss (via kseg1 aliases — uncached stores) ---
    la      $t0, _fbss_ram
    li      $t1, 0x20000000
    or      $t0, $t0, $t1           // kseg1 alias
    la      $t2, _ebss_ram
    or      $t2, $t2, $t1
2:
    // Terminate with bgeu, not beq: the 8-byte step may overshoot a .bss
    // that is not a multiple of 8 (e.g. coremark's 0x14-byte .bss), and an
    // exact-equality test would spin forever stepping ...bb0 -> bb8 past
    // the end ...bb4.  bgeu stops once the pointer reaches/passes the end.
    bgeu    $t0, $t2, 3f
    sd      $zero, 0($t0)
    daddiu  $t0, $t0, 8
    j       2b
    nop
3:

    // --- Jump to C main (RAM, kseg0 — now CACHED) ---
    // Register jump: `j`/`jal` use the PC's 256 MB region, which cannot
    // cross from 0xBFC... (ROM) to 0x800... (RAM).  Set ra to a hang
    // loop in case main ever returns.
    la      $ra, 4f
    la      $t0, main
    jr      $t0
    nop
4:
    j       4b                  // main returned: hang
    nop
.end _start

// ===================================================================
// TLB Refill Vector at 0xBFC00200 (BEV=1, R4000 offset 0x000).
// The Rick III SoC cases run from kseg0/kseg1 (unmapped), so a TLB
// miss here is unexpected.  Jump to a common handler that records the
// fault (EPC/Cause/BadVAddr into the boot log area) and loops, making
// the failure visible instead of vectoring into compiled code.
// ===================================================================
.section .text.exception_refill, "ax", @progbits
.org 0x0000
.global exc_tlb_refill_vec
exc_tlb_refill_vec:
    j       exc_tlb_refill_handler
    nop

// ===================================================================
// General Exception Vector at 0xBFC00380 (BEV=1, offset 0x180).
// Dispatch on Cause.ExcCode.  SoC cases do not install expectations;
// any exception here is a bug — record it and loop.
// ===================================================================
.section .text.exception_general, "ax", @progbits
.org 0x0000
.global exception_vector
exception_vector:
    j       exception_handler
    nop

// ===================================================================
// Handlers (placed in .text.rom — the ROM, kseg1 uncached).  The
// vectors branch here by 26-bit `j` (same 0xBFC region), and the fault
// path must work even before the app is copied to RAM.  k0/k1/t0-t2
// only — never clobber the interrupted code's registers beyond that.
// Fault log block (PA 0x1FC0FF00, kseg1 uncached): dword 0 = magic,
// dword 1 = EPC, dword 2 = Cause, dword 3 = BadVAddr.
// After logging, both handlers jump to fault_report_fail: it prints the
// fault info over the UART and writes FAIL (0) to the magic address (PA
// 0x1000_0000 via kseg1 VA 0xB0000000), so the testbench $finish-es and
// the case stops instead of spinning in an invisible loop (which would
// run to the full timeout and dump a huge VCD).
// ===================================================================
.section .text.rom, "ax", @progbits
.global exc_tlb_refill_handler
exc_tlb_refill_handler:
    dli     $t0, 0xBFC0FF00     // log base (kseg1 → PA 0x1FC0FF00)
    dli     $t1, 0x544C424652454649   // "TLBREFIL"
    sd      $t1, 0($t0)         // magic
    mfc0    $t1, $14            // EPC
    nop
    sd      $t1, 8($t0)
    mfc0    $t1, $13            // Cause
    nop
    sd      $t1, 16($t0)
    mfc0    $t1, $8             // BadVAddr
    nop
    sd      $t1, 24($t0)
    // TLB refills are EXPECTED during normal operation (a miss on an
    // unmapped/swept address) — do NOT spam the UART console with them.
    // Log to the fault block above, then write FAIL directly so the
    // testbench stops.  Only the GENERAL exception handler (a genuine RTL
    // bug) prints the full report.
    dli     $t0, 0xB0000000     // FAIL: wdata[0]=0 to PA 0x1000_0000
    sd      $zero, 0($t0)
1:  j       1b                   // fallback if the write is dropped
    nop

.global exception_handler
exception_handler:
    dli     $t0, 0xBFC0FF00
    dli     $t1, 0x47454E4558414C   // "GENEXCAL"
    sd      $t1, 0($t0)
    mfc0    $t1, $14            // EPC
    nop
    sd      $t1, 8($t0)
    mfc0    $t1, $13            // Cause (ExcCode in [6:2])
    nop
    sd      $t1, 16($t0)
    mfc0    $t1, $8             // BadVAddr
    nop
    sd      $t1, 24($t0)
    dla     $t0, gen_exc_str
    // fall through to fault_report_fail

// ===================================================================
// fault_report_fail — shared report + FAIL tail.
// Entry: $t0 = pointer to the header string (already logged).
// Uses k0/k1/t0/t1/t2 and $ra (jal) — the case is terminating (FAIL
// write ends the simulation), so clobbering caller-saved registers is
// acceptable.
// ===================================================================
fault_report_fail:
    dli     $k0, 0xBFC0FF00      // log base (reload — t0 may have changed)
    dli     $k1, 0xBFD00000      // UART base (kseg1 → PA 0x1FD00000)
    jal     print_str            // header (e.g. "TLBREFIL")
    nop
    dla     $t0, epc_str
    jal     print_str
    nop
    // NOTE: print_str/print_hex clobber k0 (scratch) — reload the log
    // base before every fault-log read so a corrupted base cannot
    // re-fault the handler itself.
    dli     $k0, 0xBFC0FF00
    ld      $t0, 8($k0)          // EPC
    jal     print_hex
    nop
    dla     $t0, cause_str
    jal     print_str
    nop
    dli     $k0, 0xBFC0FF00
    ld      $t0, 16($k0)         // Cause
    jal     print_hex
    nop
    dla     $t0, bva_str
    jal     print_str
    nop
    dli     $k0, 0xBFC0FF00
    ld      $t0, 24($k0)         // BadVAddr
    jal     print_hex
    nop
    dla     $t0, nl_str
    jal     print_str
    nop
    // Drain TX (TEMT) so the report is fully emitted before FAIL.
1:  lw      $t1, 0x14($k1)       // LSR (word-spaced register address)
    andi    $t1, $t1, 0x40       // TEMT (bit 6)
    beq     $t1, $0, 1b
    nop
    // FAIL: wdata[0]=0 to PA 0x1000_0000 (kseg1 VA 0xB0000000)
    dli     $t0, 0xB0000000
    sd      $zero, 0($t0)
2:  j       2b                   // fallback if the write is dropped
    nop

// -------------------------------------------------------------------
// UART helpers (k1 = UART base).
// print_str: $t0 = NUL-terminated string pointer.  Clobbers t0/t1/t2.
// print_hex: $t0 = 64-bit value → 16 hex digits.  Clobbers t0/t1/t2/k0.
// -------------------------------------------------------------------
print_str:
    lbu     $t1, 0($t0)
    beq     $t1, $0, 3f
    nop
2:  // wait THRE (transmit holding register empty) — word loads/stores:
    // the AHB bridge derives the register index from HADDR[2:0], and a
    // byte store at an odd word offset would select the WRONG register.
    lw      $t2, 0x14($k1)       // LSR
    andi    $t2, $t2, 0x20       // THRE (bit 5)
    beq     $t2, $0, 2b
    nop
    sw      $t1, 0x00($k1)       // THR
    daddiu  $t0, $t0, 1
    lbu     $t1, 0($t0)
    bne     $t1, $0, 2b
    nop
3:  jr      $ra
    nop

print_hex:
    dli     $t2, 60              // bit offset of the top nibble
2:  dsrl    $t1, $t0, $t2
    andi    $t1, $t1, 0xf
    sltiu   $k0, $t1, 10
    bne     $k0, $0, 3f
    daddiu  $t1, $t1, 0x30       // '0' + n (delay slot — always runs)
    daddiu  $t1, $t1, 7          // 'A' - '0' - 10 for n >= 10
3:  // wait THRE
    lw      $k0, 0x14($k1)
    andi    $k0, $k0, 0x20
    beq     $k0, $0, 3b
    nop
    sw      $t1, 0x00($k1)       // THR
    beq     $t2, $0, 4f          // last nibble (offset 0) done
    daddiu  $t2, $t2, -4
    j       2b
    nop
4:  jr      $ra
    nop

// -------------------------------------------------------------------
// Report strings (ROM — .rodata.rom is folded into .text.rom)
// -------------------------------------------------------------------
.section .rodata.rom, "a", @progbits
.align 3
gen_exc_str:    .asciiz "GENEXCAL EPC="
epc_str:        .asciiz " Cause="
cause_str:      .asciiz " BadVAddr="
bva_str:        .asciiz ""
nl_str:         .asciiz "\r\n"
