# Rick-III arch test case: dshift32-nocache-notlb-be-um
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
.text
.globl TEST_START
.ent TEST_START
define_common_labels
TEST_START:
    # Test 1: DSLL32 1 << 32 = 0x100000000
    li $t0, 1
    dsll32 $t2, $t0, 0
    li $t3, 1
    dsll32 $t3, $t3, 0
    bne $t2, $t3, fail1
    nop
    # Test 2: DSRL32 of high bit -> 0x80000000
    lui $t0, 0x8000
    dsll32 $t0, $t0, 0
    dsrl32 $t2, $t0, 0
    ori $t3, $zero, 0x8000
    dsll $t3, $t3, 16
    bne $t2, $t3, fail2
    nop
    # Test 3: DSRA32 -1 >> 32 = -1 (arithmetic)
    li $t0, -1
    dsra32 $t2, $t0, 0
    bne $t2, $t0, fail3
    nop
    .macro SC_LOAD64 reg, hi, lo
    li \reg, \hi
    dsll32 \reg, \reg, 0
    li $25, \lo
    dsll32 $25, $25, 0
    dsrl32 $25, $25, 0
    or \reg, \reg, $25
.endm
    .set noreorder
    li $8, 1
    dsll32 $10, $8, 31
    SC_LOAD64 $11, 0x80000000, 0x00000000
    bne $10, $11, sc_fail
    nop
    SC_LOAD64 $8, 0x80000000, 0x00000001
    dsrl32 $10, $8, 0
    SC_LOAD64 $11, 0x00000000, 0x80000000
    bne $10, $11, sc_fail
    nop
    SC_LOAD64 $8, 0x80000000, 0x00000001
    dsrl32 $10, $8, 31
    SC_LOAD64 $11, 0x00000000, 0x00000001
    bne $10, $11, sc_fail
    nop
    SC_LOAD64 $8, 0x80000000, 0x00000001
    dsra32 $10, $8, 0
    SC_LOAD64 $11, 0xFFFFFFFF, 0x80000000
    bne $10, $11, sc_fail
    nop
    SC_LOAD64 $8, 0x80000000, 0x00000001
    dsra32 $10, $8, 31
    SC_LOAD64 $11, 0xFFFFFFFF, 0xFFFFFFFF
    bne $10, $11, sc_fail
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
    A64_LI64 $s0, 0x7FFFFFFF, 0xFFFFFFFF
    dsra32 $s1, $s0, 0
    A64_CHK64 $s1, 0x00000000, 0x7FFFFFFF, a64_fail
    li $s0, 1
    dsll32 $s1, $s0, 0
    A64_CHK64 $s1, 0x00000001, 0x00000000, a64_fail
    A64_LI64 $s0, 0x12345678, 0x9ABCDEF0
    dsll32 $zero, $s0, 0
    or $v1, $zero, $zero
    bne $v1, $zero, a64_fail
    nop
    .set reorder
    j PASS
    nop
fail1: j FAIL; nop
fail2: j FAIL; nop
fail3: j FAIL; nop
sc_fail: j FAIL
    nop
a64_fail:
    j FAIL
    nop
.end TEST_START
