// common/crt0.S — minimal Rick-III SoC reset stub.
//
// Reset/BEV=1 fetches at 0xBFC00000 (kseg1, uncached).  This stub:
//   1. forces BEV=1 and clears KSU/ERL/EXL/IEc in Status (boot-time state)
//   2. sets up the stack (kseg0, cached)
//   3. calls main() and loops forever after main returns.
//
// Cases may add their own exception vectors later (see the rick-arch-tests
// kernel for the R4000 vector layout at 0xBFC00200 / 0xBFC00380).

.section .text.boot, "ax", @progbits
.org 0x0000
.global _start
.ent _start
_start:
    // BEV=1 (bit 22); clear bits [5:0] (KSU, ERL, EXL, IEc)
    mfc0 $k0, $12
    nop
    li   $k1, 0x00400000
    or   $k0, $k0, $k1
    li   $k1, -64            // 0xFFFFFFFFFFFFFFC0
    and  $k0, $k0, $k1
    mtc0 $k0, $12

    li   $sp, 0x80800000     // kseg0 stack

    jal  main
    nop
1:
    j    1b                  // main returned: hang
    nop

.end _start
