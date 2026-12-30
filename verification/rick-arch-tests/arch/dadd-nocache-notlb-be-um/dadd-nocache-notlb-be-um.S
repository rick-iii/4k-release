# Rick-III arch test case: dadd-nocache-notlb-be-um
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
# dadd.S — DADD (64-bit signed, overflow-trapping) + DADDU checks.
# 64-bit boundary patterns plus DADD overflow (EX_OV, ExcCode 12).
.text
.globl TEST_START
.ent TEST_START
define_common_labels
TEST_START:
    # --- DADDU basic (no trap). Build 64-bit operands explicitly. ---
    # 1 + 1 = 2
    li $t1, 1
    li $t2, 1
    daddu $t0, $t1, $t2
    li $t9, 2
    bne $t0, $t9, fail1
    nop
    # 0xFFFFFFFF + 1 = 0x100000000
    li $t1, 0xFFFFFFFF
    dsll $t1, $t1, 32
    dsrl $t1, $t1, 32 # $t1 = 0x00000000FFFFFFFF (zero-extended)
    li $t2, 1
    daddu $t0, $t1, $t2
    li $t9, 1
    dsll $t9, $t9, 32 # $t9 = 0x100000000
    bne $t0, $t9, fail1
    nop
    # -1 + 1 = 0
    li $t1, -1
    li $t2, 1
    daddu $t0, $t1, $t2
    bne $t0, $zero, fail1
    nop
    # 0x7FFFFFFFFFFFFFFF + 1 = 0x8000000000000000 (daddu: no trap)
    li $t1, 0xFFFFFFFF
    dsrl $t1, $t1, 1 # $t1 = 0x7FFFFFFFFFFFFFFF (max)
    li $t2, 1
    daddu $t0, $t1, $t2
    li $t9, 0x80000000
    dsll $t9, $t9, 32 # $t9 = 0x8000000000000000
    bne $t0, $t9, fail1
    nop
    # --- Signed DADD, no overflow ---
    # 5 + 7 = 12
    li $t1, 5
    li $t2, 7
    dadd $t0, $t1, $t2
    li $t9, 12
    bne $t0, $t9, fail1
    nop
    # max + (-1) = 0x7FFFFFFFFFFFFFFE (no trap)
    lui $t1, 0x7FFF
    ori $t1, $t1, 0xFFFF
    dsll $t1, $t1, 16
    ori $t1, $t1, 0xFFFF
    dsll $t1, $t1, 16
    ori $t1, $t1, 0xFFFF
    li $t2, -1
    dadd $t0, $t1, $t2
    li $t9, 0xFFFFFFFF
    dsrl $t9, $t9, 1 # $t9 = 0x7FFFFFFFFFFFFFFF
    daddiu $t9, $t9, -1 # $t9 = 0x7FFFFFFFFFFFFFFE
    bne $t0, $t9, fail1
    nop
    # --- DADD overflow -> EX_OV ---
    # max + 1
    li $t1, 0xFFFFFFFF
    dsrl $t1, $t1, 1 # $t1 = 0x7FFFFFFFFFFFFFFF (max)
    li $t2, 1
    EXC_EXPECT 12
    dadd $t0, $t1, $t2
    EXC_UNEXPECTED
    # max + max
    lui $t1, 0x7FFF
    ori $t1, $t1, 0xFFFF
    dsll $t1, $t1, 16
    ori $t1, $t1, 0xFFFF
    dsll $t1, $t1, 16
    ori $t1, $t1, 0xFFFF
    move $t2, $t1
    EXC_EXPECT 12
    dadd $t0, $t1, $t2
    EXC_UNEXPECTED
    # min + (-1) -> negative overflow
    li $t1, 0x80000000
    dsll $t1, $t1, 32 # $t1 = 0x8000000000000000
    li $t2, -1
    EXC_EXPECT 12
    dadd $t0, $t1, $t2
    EXC_UNEXPECTED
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
    A64_LI64 $s0, 0x7FFFFFFF, 0xFFFFFFFF
    A64_LI64 $s1, 0x00000000, 0x00000001
    daddu $s2, $s0, $s1
    A64_CHK64 $s2, 0x80000000, 0x00000000, a64_fail
    li $s1, 1
    li $s2, 0x11111111
    EXC_EXPECT 12
    dadd $s2, $s0, $s1
    EXC_UNEXPECTED
    li $v1, 0x11111111
    bne $s2, $v1, a64_fail
    nop
    A64_LI64 $s0, 0x12345678, 0x9ABCDEF0
    li $s1, 1
    dadd $zero, $s0, $s1
    or $v1, $zero, $zero
    bne $v1, $zero, a64_fail
    nop
    .set reorder
    j PASS
    nop
fail1: j FAIL; nop
a64_fail:
    j FAIL
    nop
.end TEST_START
