// soc/software/cases/linux/boot_stub.S — Rick-III Linux boot stub.
//
// Loaded into the boot RAM via MEM_INIT_FILE (reset vector @0xBFC00000).
// Rick III hardware leaves all R4000 state undefined at reset, so the
// stub must (a) make the CPU safe to execute from (BEV=1, kernel mode,
// interrupts off, kseg1 uncached — the reset default), (b) pass the
// MIPS standard firmware arguments (a0-a3 = argc/argv/envp/prom — all 0
// here; CONFIG_CMDLINE carries console=), and (c) jump to the Linux
// kernel entry point, which itself does all CPU/MMU/cache init.
//
// The kernel is linked at 0xffffffff80100000 (kseg0 alias of PA
// 0x00100000 in main RAM); the SoC loads it there with MEM_INIT_FILE2.
// The entry offset (kernel_entry - 0xffffffff80100000) is stamped into
// this file by the build (BOOT_STUB_KERNEL_ENTRY below).
//
// Note on the jump: this code runs at 0xBFC00000 (kseg1, uncached) on a
// 64-bit core.  The kernel entry is a kseg0 (cached) address in a
// different 256 MB region, so we must use a full 64-bit `dla` + `jr`,
// not a PC-relative `j`.
//
// Register convention at kernel entry (KSEG0):
//   a0 = argc (0)   a1 = argv (0)   a2 = envp (0)   a3 = prom (0)

.section .text, "ax"
.org 0x0
.globl _start
.ent _start
.set noreorder
.set noat
_start:
    // --- CP0: keep reset defaults (BEV=1 → our own vectors live in the
    // boot RAM; we never trigger an exception before jumping to Linux) ---
    // Ensure kernel mode + interrupts off (belt & braces; reset gives
    // this anyway).
    mfc0    $k0, $12            // STATUS
    li      $k1, -64            // clear KSU|ERL|EXL|IE (bits 5:0)
    and     $k0, $k0, $k1
    mtc0    $k0, $12
    nop
    nop

    // --- Config.K0 = 3 (cacheable): this is FIRMWARE's job.  R4000 Linux
    // preserves whatever K0 the bootloader left (coherency_setup() reads
    // Config and writes the same value back), so if we don't set K0 here
    // the ENTIRE kernel runs uncached — every fetch/load/store is a full
    // AXI round-trip and boot crawls (the original "slow boot" symptom).
    // The RTL caches zero-init their tags (valid=0) and the I$ has a
    // bypass->cached transition invalidation, so switching to cached here
    // is safe: the first kseg0 accesses simply miss and refill.  Kseg1
    // (this stub) and the UART stay uncached regardless of K0.
    mfc0    $k0, $16            // CONFIG
    dli     $k1, -8             // mask to clear K0 bits [2:0]
    and     $k0, $k0, $k1
    ori     $k0, $k0, 3         // K0 = 3 (cacheable, noncoherent, write-back)
    mtc0    $k0, $16
    nop
    nop

    // --- Firmware args: argc=argv=envp=prom=0 ---
    daddu   $a0, $zero, $zero
    daddu   $a1, $zero, $zero
    daddu   $a2, $zero, $zero
    daddu   $a3, $zero, $zero

    // --- 16550 console init (firmware duty): Linux's 8250 earlycon polls
    // LSR.THRE before every character and never programs the baud divisor
    // itself — it expects the MICROCODE/bootloader to have configured the
    // console clock.  With the reset divisor 0 the UART's baud-enable never
    // fires, the transmitter never shifts, THRE stays clear and earlycon
    // spins forever.  Program 8N1 @ ~115200 (divisor 27 = 50MHz/16/115200)
    // exactly like the uart.c case driver does.
    // UART regs are word-addressed off 0xbfd00000 with 8-bit registers:
    //   LCR=0x0C (DLAB=bit7), DLL=0x00, DLM=0x04, FCR/THR=0x00/0x08, LSR=0x14
    dli     $k1, 0xffffffffbfd00000   // UART base (kseg1, uncached)
    li      $k0, 0x83                 // LCR: DLAB=1, 8N1
    sb      $k0, 0x0c($k1)            // LCR (reg 3)
    li      $k0, 27                   // divisor low  (50 MHz / (16 x 115200) = 27.1)
    sb      $k0, 0x00($k1)            // DLL (reg 0)
    li      $k0, 0x00
    sb      $k0, 0x04($k1)            // DLM (reg 1)
    li      $k0, 0x03                 // LCR: DLAB=0, 8N1
    sb      $k0, 0x0c($k1)            // LCR (reg 3)
    sb      $zero, 0x08($k1)          // FCR = 0 (no FIFO)
    sync

    // --- Stack: give Linux a valid SP before it runs (kseg0, main RAM
    // top; Linux will switch to its own task stacks immediately). ---
    dli     $sp, 0xffffffff80ffffff   // 16 MB RAM end - 1 (kseg0 alias)

    // --- Jump to the kernel entry (value below is patched by build) ---
    dli     $t0, 0xffffffff808b0338   // BOOT_STUB_KERNEL_ENTRY
    jr      $t0
    nop
1:  j       1b                       // never reached
    nop
.end _start
