# Rick-III arch test case: branch_adel_hold-cache-tlb-el-mm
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
.data
.align 3
load_src:
    .word 0x12345678
.text
.globl TEST_START
.ent TEST_START
define_common_labels
TEST_START:
    li $sp, 0xBFC0F000
    la $s2, load_src
    li $t0, 0x20000000
    subu $s2, $s2, $t0
    li $s0, 0
    li $ra, 0x5a5a
    la $s1, resume1
    la $s5, resume1
    addiu $s5, $s5, 2
    EXC_EXPECT_HANDLER 4, adel_skip, 2
    lw $s0, 0($s2)
    jalr $ra, $s5
    nop
resume1:
    li $t0, 0x12345678
    bne $s0, $t0, fail
    nop
    li $t0, 0x5a5a
    bne $ra, $t0, fail
    nop
    li $s0, 0
    la $s1, resume2
    la $s5, resume2
    addiu $s5, $s5, 1
    EXC_EXPECT_HANDLER 4, adel_skip, 2
    addiu $s0, $zero, 0x4321
    jr $s5
    syscall
resume2:
    li $t0, 0x4321
    bne $s0, $t0, fail
    nop
    j PASS
    nop
fail:
    j FAIL
    nop
adel_skip:
    mtc0 $s1, $14
    nop
    eret
    nop
.end TEST_START
