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
    lui $s7, 0xBFC0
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
    lui $s7, 0xBFC0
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
    lui $s7, 0xBFC0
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
    lui $s7, 0xBFC0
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
    lui $s7, 0xBFC0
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
.section .text.boot, "ax", @progbits
.org 0x0000
.global _start
_start:
    mfc0 $k0, $12
    nop
    li $k1, 0x00800000
    or $k0, $k0, $k1
    li $k1, -64
    and $k0, $k0, $k1
    mtc0 $k0, $12
    li $sp, 0x80800000
    mfc0 $t0, $16
    nop
    li $k1, -4
    and $t0, $t0, $k1
    ori $t0, $t0, 0x3
    mtc0 $t0, $16
    jal tlb_flush_all
    nop
    li $t0, 0xBFC07008
    sd $zero, 0($t0)
    sd $zero, 8($t0)
    jal mmu_user_code_init
    nop
    mfc0 $k0, $12
    nop
    li $k1, ~0x0018
    and $k0, $k0, $k1
    mtc0 $k0, $12
    jal mmu_highxuseg_init
    nop
    la $t0, TEST_START
    li $t1, 0x20000000
    sub $t0, $t0, $t1
    jr $t0
    nop
.section .text, "ax", @progbits
.global PASS
PASS:
    li $t0, 0x1
    lui $at, 0xB000
    sw $t0, 0($at)
1: b 1b
    nop
.global FAIL
FAIL:
    li $t0, 0x0
    lui $at, 0xB000
    sw $t0, 0($at)
2: b 2b
    nop
