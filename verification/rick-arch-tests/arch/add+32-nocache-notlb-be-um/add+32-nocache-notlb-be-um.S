# Rick-III arch test case: add+32-nocache-notlb-be-um
# Configuration: caches off, TLB off, endian BE, mode user, FPU no
.macro declare_test_labels
.extern _start
.extern PASS
.extern FAIL
.align 5
.global TEST_START
TEST_START:
.endm
.macro define_common_labels
.extern _start
.extern PASS
.extern FAIL
.align 5
.global TEST_START
TEST_START:
.endm
.macro EXC_EXPECT cause
    lui $s7, 0x0040
    addiu $s7, $s7, 0x7020
    la $t8, 98f
    sw $t8, 0($s7)
    li $t8, \cause
    sw $t8, 8($s7)
    li $t8, 1
    sw $t8, 16($s7)
    sw $zero, 24($s7)
    sw $zero, 32($s7)
    nop
98:
.endm
.macro EXC_EXPECT_LOOSE cause
    lui $s7, 0x0040
    addiu $s7, $s7, 0x7020
    sw $zero, 0($s7)
    li $t8, \cause
    sw $t8, 8($s7)
    li $t8, 2
    sw $t8, 16($s7)
    sw $zero, 24($s7)
    sw $zero, 32($s7)
    nop
98:
.endm
.macro EXC_EXPECT_BADVADDR cause, badvaddr
    lui $s7, 0x0040
    addiu $s7, $s7, 0x7020
    la $t8, 98f
    sw $t8, 0($s7)
    li $t8, \cause
    sw $t8, 8($s7)
    li $t8, 3
    sw $t8, 16($s7)
    li $t8, \badvaddr
    sw $t8, 24($s7)
    sw $zero, 32($s7)
    nop
98:
.endm
.macro EXC_EXPECT_HANDLER cause, handler, mode
    lui $s7, 0x0040
    addiu $s7, $s7, 0x7020
    sw $zero, 0($s7)
    li $t8, \cause
    sw $t8, 8($s7)
    li $t8, \mode
    sw $t8, 16($s7)
    sw $zero, 24($s7)
    la $t8, \handler
    sw $t8, 32($s7)
    nop
98:
.endm
.macro EXC_UNEXPECTED
    lui $s7, 0x0040
    addiu $s7, $s7, 0x7030
    lw $t8, 0($s7)
    beqz $t8, 1f
    nop
    j FAIL
    nop
1: sw $zero, 0($s7)
.endm
.macro CHECK3 op, rd, rs, rt, rs_val, rt_val, exp, fail
    li \rs, \rs_val
    li \rt, \rt_val
    \op \rd, \rs, \rt
    li $t9, \exp
    bne \rd, $t9, \fail
    nop
.endm
.macro CHECK2I op, rd, rs, imm, rs_val, exp, fail
    li \rs, \rs_val
    \op \rd, \rs, \imm
    li $t9, \exp
    bne \rd, $t9, \fail
    nop
.endm
# add.S — ADD (signed, overflow-trapping) with comprehensive coverage.
# Coverage mirrors the arithmetic corner cases exercised for ADD:
# 1. Basic values: 0, 1, powers of two, carry propagation
# 2. Sign boundary: 0x7FFFFFFF / 0x80000000 transitions
# 3. Alternating patterns 0x55555555 / 0xAAAAAAAA
# 4. Overflow (EX_OV, ExcCode 12): each case verified strictly — cause,
# EPC (points at the faulting ADD), and skip-to-next-instruction.
# Uses ADDU for the non-trapping checks (ADD would trap on the same inputs
# only when they overflow — verified separately below).
.text
.globl TEST_START
.ent TEST_START
define_common_labels
TEST_START:
    # --- Basic sums (ADDU, no trap) ---
    CHECK3 addu, $t0, $t1, $t2, 0x00000000, 0x00000000, 0x00000000, fail1
    CHECK3 addu, $t0, $t1, $t2, 0x00000001, 0x00000001, 0x00000002, fail1
    CHECK3 addu, $t0, $t1, $t2, 0x00000001, 0xFFFFFFFF, 0x00000000, fail1 # wrap
    CHECK3 addu, $t0, $t1, $t2, 0x12345678, 0x0FEDCBA9, 0x22222221, fail1
    CHECK3 addu, $t0, $t1, $t2, 0x80000000, 0x80000001, 0x00000001, fail1 # 0x100000001 wraps
    CHECK3 addu, $t0, $t1, $t2, 0x7FFFFFFF, 0x00000001, 0x80000000, fail1 # max+1 (no addu trap)
    # --- Alternating patterns ---
    CHECK3 addu, $t0, $t1, $t2, 0x55555555, 0x55555555, 0xAAAAAAAA, fail1
    CHECK3 addu, $t0, $t1, $t2, 0xAAAAAAAA, 0x55555555, 0xFFFFFFFF, fail1
    CHECK3 addu, $t0, $t1, $t2, 0xAAAAAAAA, 0xAAAAAAAA, 0x55555554, fail1
    CHECK3 addu, $t0, $t1, $t2, 0xFFFFFFFF, 0xFFFFFFFF, 0xFFFFFFFE, fail1
    # --- Signed ADD, no overflow (must NOT trap) ---
    CHECK3 add, $t0, $t1, $t2, 0x00000005, 0x00000007, 0x0000000C, fail1
    CHECK3 add, $t0, $t1, $t2, 0x3FFFFFFF, 0x40000000, 0x7FFFFFFF, fail1 # no overflow
    CHECK3 add, $t0, $t1, $t2, 0xFFFFFFFF, 0x00000002, 0x00000001, fail1 # -1 + 2 = 1
    # --- ADD overflow -> EX_OV, EPC points at the ADD ---
    # 0x7FFFFFFF + 1 (positive overflow)
    li $t1, 0x7FFFFFFF
    li $t2, 1
    EXC_EXPECT 12
    add $t0, $t1, $t2
    EXC_UNEXPECTED
    # 0x7FFFFFFF + 0x7FFFFFFF (positive overflow)
    li $t1, 0x7FFFFFFF
    li $t2, 0x7FFFFFFF
    EXC_EXPECT 12
    add $t0, $t1, $t2
    EXC_UNEXPECTED
    # 0x80000000 + 0xFFFFFFFF (negative overflow: -2147483648 + -1)
    li $t1, 0x80000000
    li $t2, 0xFFFFFFFF
    EXC_EXPECT 12
    add $t0, $t1, $t2
    EXC_UNEXPECTED
    # 0x80000000 + 0x80000000 (negative overflow)
    li $t1, 0x80000000
    li $t2, 0x80000000
    EXC_EXPECT 12
    add $t0, $t1, $t2
    EXC_UNEXPECTED
    # 0x7FFFFFFF + 0x00000002 (positive overflow, carry into sign)
    li $t1, 0x7FFFFFFF
    li $t2, 0x00000002
    EXC_EXPECT 12
    add $t0, $t1, $t2
    EXC_UNEXPECTED
    # --- Boundary: 0x7FFFFFFF + (-1) = 0x7FFFFFFE (no overflow) ---
    CHECK3 add, $t0, $t1, $t2, 0x7FFFFFFF, 0xFFFFFFFF, 0x7FFFFFFE, fail1
    # 0x80000000 + 1 = 0x80000001 (no overflow: negative + positive)
    CHECK3 add, $t0, $t1, $t2, 0x80000000, 0x00000001, 0x80000001, fail1
    # --- Register-writeback integrity under CACHED execution ---
    # The boot GPR-init leaves 0xdeadbeefdeadbeef in the s-regs. dhrystone
    # exposed a writeback corruption: a pointer-setup `lui s5,0x8000;
    # daddiu s5,s5,5632` wrote 0xdeadbeefdeadd4ef (boot pattern + stale
    # offset) instead of 0x80001600 when an icache fetch stall + reexec
    # re-captured a ghost ALU result (same family as the MFLO #9 bug).
    # Re-run that pattern and check every writeback is EXACT. lui in the
    # 64-bit ABI sign-extends (0xFFFFFFFF80000000); daddiu/ori keep it.
    lui $s0, 0x8000
    daddiu $s1, $s0, 0x1600
    daddiu $s2, $s1, 0x65c
    ori $s3, $s0, 0x1234
    daddiu $s4, $s3, -0x1000
    dsubu $s5, $s2, $s1
    dli $t0, 0xffffffff80000000
    bne $s0, $t0, fail2
    nop
    dli $t0, 0xffffffff80001600
    bne $s1, $t0, fail2
    nop
    dli $t0, 0xffffffff80001c5c
    bne $s2, $t0, fail2
    nop
    dli $t0, 0xffffffff80001234
    bne $s3, $t0, fail2
    nop
    dli $t0, 0xffffffff80000234
    bne $s4, $t0, fail2
    nop
    dli $t0, 0x000000000000065c
    bne $s5, $t0, fail2
    nop
    .set noreorder
    .macro A64_LI64 reg, hi, lo
        lui $at, ((\hi >> 16) & 0xFFFF)
        ori $at, $at, (\hi & 0xFFFF)
        dsll32 $at, $at, 0
        lui \reg, ((\lo >> 16) & 0xFFFF)
        ori \reg, \reg, (\lo & 0xFFFF)
        dsll32 \reg, \reg, 0
        dsrl32 \reg, \reg, 0
        or \reg, \reg, $at
    .endm
    .macro A64_CHK64 reg, hi, lo, lbl
        A64_LI64 $v1, \hi, \lo
        bne \reg, $v1, \lbl
        nop
    .endm
    li $s0, 0x7FFFFFFF
    li $s1, 1
    addu $s2, $s0, $s1
    A64_CHK64 $s2, 0xFFFFFFFF, 0x80000000, a64_fail
    li $s2, 0x11111111
    EXC_EXPECT 12
    add $s2, $s0, $s1
    EXC_UNEXPECTED
    li $v1, 0x11111111
    bne $s2, $v1, a64_fail
    nop
    A64_LI64 $s0, 0x12345678, 0x9ABCDEF0
    li $s1, 1
    addu $zero, $s0, $s1
    or $v1, $zero, $zero
    bne $v1, $zero, a64_fail
    nop
    li $s0, 0x7FFFFFFF
    li $s1, 1
    EXC_EXPECT 12
    add $zero, $s0, $s1
    EXC_UNEXPECTED
    or $v1, $zero, $zero
    bne $v1, $zero, a64_fail
    nop
    .set reorder
    j PASS
    nop
fail1: j FAIL; nop
fail2: j FAIL; nop
a64_fail:
    j FAIL
    nop
.end TEST_START
