# Rick-III arch test case: user_itype_imm_funct-cache-tlb-el-mm
# Configuration: caches on, TLB on, endian EL, mode machine, FPU no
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
.text
.globl TEST_START
.ent TEST_START
define_common_labels
    .set noreorder
    li $sp, 0xBFC0F000
    li $s5, 0xFFFF
    li $a1, 0x100
    lui $s7, 0xBFC0
    addiu $s7, $s7, 0x7020
    la $t8, real_dsll
    sw $t8, 0($s7)
    li $t8, 10
    sw $t8, 8($s7)
    li $t8, 1
    sw $t8, 16($s7)
    sw $zero, 24($s7)
    la $t8, ri_exit_handler
    sw $t8, 32($s7)
    nop
    li $t8, 0x123
    li $t9, 0x10400010
    mtc0 $t9, $12
    nop
    nop
    nop
    nop
    .word 0x24080014
    .word 0x24090016
    .word 0x240A0017
    .word 0x240B0038
    .word 0x240F003A
    .word 0x2410003B
    .word 0x2411003C
    .word 0x2412003E
    .word 0x2413003F
    .word 0x2401FFF8
    .word 0x24A50056
    .word 0x34140038
    .word 0x32B5003A
    .word 0x28160017
    .word 0x3C170038
    li $a0, 0
    .word 0x10000038
    .word 0x24020038
    .space 220, 0
    .word 0x24040017
real_dsll:
    dsll $24, $24, 1
    li $t9, -8
    bne $1, $t9, fail
    nop
    li $t9, 0x14
    bne $8, $t9, fail
    nop
    li $t9, 0x16
    bne $9, $t9, fail
    nop
    li $t9, 0x17
    bne $10, $t9, fail
    nop
    li $t9, 0x38
    bne $11, $t9, fail
    nop
    li $t9, 0x3a
    bne $15, $t9, fail
    nop
    li $t9, 0x3b
    bne $16, $t9, fail
    nop
    li $t9, 0x3c
    bne $17, $t9, fail
    nop
    li $t9, 0x3e
    bne $18, $t9, fail
    nop
    li $t9, 0x3f
    bne $19, $t9, fail
    nop
    li $t9, 0x156
    bne $5, $t9, fail
    nop
    li $t9, 0x38
    bne $20, $t9, fail
    nop
    li $t9, 0x3a
    bne $21, $t9, fail
    nop
    li $t9, 1
    bne $22, $t9, fail
    nop
    li $t9, 0x00380000
    bne $23, $t9, fail
    nop
    li $t9, 0x17
    bne $4, $t9, fail
    nop
    li $t9, 0x38
    bne $2, $t9, fail
    nop
    li $t9, 0x123
    bne $24, $t9, fail
    nop
    mfc0 $t9, $12
    nop
    andi $t9, $t9, 0x18
    bnez $t9, fail
    nop
    j PASS
    nop
fail:
    j FAIL
    nop
.end TEST_START
.balign 32
.ent ri_exit_handler
ri_exit_handler:
    lui $k0, 0xBFC0
    addiu $k0, $k0, 0x7020
    sw $zero, 16($k0)
    mfc0 $k0, $12
    nop
    li $k1, ~(3 << 3)
    and $k0, $k0, $k1
    mtc0 $k0, $12
    nop
    dmfc0 $k0, $14
    nop
    daddiu $k0, $k0, 4
    mtc0 $k0, $14
    nop
    eret
    nop
.end ri_exit_handler
