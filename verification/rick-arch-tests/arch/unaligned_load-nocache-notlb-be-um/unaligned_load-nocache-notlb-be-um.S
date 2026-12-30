# Rick-III arch test case: unaligned_load-nocache-notlb-be-um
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
    .set noreorder
TEST_START:
    lui $8, (((((0x0040 << 16) | ((0xBFC00000) & 0xFFFF))) >> 16) & 0xFFFF)
    ori $8, $8, 0x0F00
    li $9, 0
    li $10, 32
1: sb $9, 0($8)
    addiu $10, $10, -1
    addiu $9, $9, 1
    addu $8, $8, 1
    bnez $10, 1b
    nop
    sync
    nop
    lui $20, (((((0x0040 << 16) | ((0xBFC00000) & 0xFFFF))) >> 16) & 0xFFFF)
    ori $20, $20, 0x0F00
    li $22, 0
    li $23, 9
loop:
    addu $t0, $20, $22
    or $t1, $zero, $zero
    ldl $t1, 0($t0)
    ldr $t1, 7($t0)
    or $t2, $zero, $zero
    lbu $t3, 7($t0)
    or $t2, $t2, $t3
    lbu $t3, 6($t0)
    dsll $t3, $t3, 8
    or $t2, $t2, $t3
    lbu $t3, 5($t0)
    dsll $t3, $t3, 16
    or $t2, $t2, $t3
    lbu $t3, 4($t0)
    dsll $t3, $t3, 24
    or $t2, $t2, $t3
    lbu $t3, 3($t0)
    dsll $t3, $t3, 32
    or $t2, $t2, $t3
    lbu $t3, 2($t0)
    dsll $t3, $t3, 40
    or $t2, $t2, $t3
    lbu $t3, 1($t0)
    dsll $t3, $t3, 48
    or $t2, $t2, $t3
    lbu $t3, 0($t0)
    dsll $t3, $t3, 56
    or $t2, $t2, $t3
    bne $t1, $t2, fail1
    nop
    addiu $22, $22, 1
    addiu $23, $23, -1
    bnez $23, loop
    nop
    j PASS
    nop
fail1:
    j FAIL
    nop
.end TEST_START
