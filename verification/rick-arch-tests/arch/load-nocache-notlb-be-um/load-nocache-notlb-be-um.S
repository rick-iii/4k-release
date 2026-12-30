# Rick-III arch test case: load-nocache-notlb-be-um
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
    li $sp, ((0x0040 << 16) | ((0xBFC0F000) & 0xFFFF))
    li $t0, 0x12345678
    li $t1, 0xABCD
    sd $t0, 0($sp)
    sd $t1, 8($sp)
    ld $t2, 0($sp)
    bne $t2, $t0, fail1
    nop
    lw $t2, 4($sp)
    li $t3, 0x12345678
    bne $t2, $t3, fail2
    nop
    lh $t2, 6($sp)
    li $t3, 0x5678
    bne $t2, $t3, fail3
    nop
    lb $t2, 7($sp)
    li $t3, 0x78
    bne $t2, $t3, fail4
    nop
    li $t0, ((0x0040 << 16) | ((0xBFC0F100) & 0xFFFF))
    sd $t0, 16($sp)
    daddiu $t1, $zero, 0x1122
    dsll $t1, $t1, 16
    ori $t1, $t1, 0x3344
    dsll $t1, $t1, 16
    ori $t1, $t1, 0x5566
    dsll $t1, $t1, 16
    ori $t1, $t1, 0x7788
    sd $t1, 0($t0)
    ld $t0, 16($sp)
    ld $t0, 0($t0)
    bne $t0, $t1, fail5
    nop
    li $t0, ((0x0040 << 16) | ((0xBFC0F200) & 0xFFFF))
    li $t1, 0xAABBCCDD
    sw $t1, 0($t0)
    sd $t0, 24($sp)
    ld $t0, 24($sp)
    lw $t0, 0($t0)
    li $t1, 0xAABBCCDD
    bne $t0, $t1, fail6
    nop
    ld $t0, 24($sp)
    lh $t0, 2($t0)
    li $t1, 0xFFFFCCDD
    bne $t0, $t1, fail7
    nop
    ld $t0, 24($sp)
    lb $t0, 3($t0)
    li $t1, 0xFFFFFFFFFFFFFFDD
    bne $t0, $t1, fail8
    nop
    ld $t0, 24($sp)
    lbu $t0, 3($t0)
    li $t1, 0xDD
    bne $t0, $t1, fail9
    nop
    ld $t0, 24($sp)
    lhu $t0, 2($t0)
    li $t1, 0xCCDD
    bne $t0, $t1, fail10
    nop
    ld $t0, 24($sp)
    lwu $t0, 0($t0)
    li $t1, 0xAABBCCDD
    dsll $t1, $t1, 32
    dsrl $t1, $t1, 32
    bne $t0, $t1, fail11
    nop
    j PASS
    nop
fail1: j FAIL; nop
fail2: j FAIL; nop
fail3: j FAIL; nop
fail4: j FAIL; nop
fail5: j FAIL; nop
fail6: j FAIL; nop
fail7: j FAIL; nop
fail8: j FAIL; nop
fail9: j FAIL; nop
fail10: j FAIL; nop
fail11: j FAIL; nop
.end TEST_START
