# Rick-III arch test case: cacheop_collide-cache-tlb-el-mm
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
    li $s0, 0x9FC02000
    li $s1, 0x9FC02200
    li $a0, 0xBFC02000
    li $a1, 0xBFC02200
    dli $t0, 0x1111111122222222
    sd $t0, 0($a0)
    dli $t0, 0x5555555566666666
    sd $t0, 0($a1)
    sync
    nop
    ld $t1, 0($s0)
    ld $t2, 0($s1)
    dli $t0, 0x1111111122222222
    bne $t1, $t0, fail
    nop
    dli $t0, 0x5555555566666666
    bne $t2, $t0, fail
    nop
win1:
    ld $t3, 0($s0)
    cache 0x05, 0($s1)
    dli $t0, 0x1111111122222222
    bne $t3, $t0, fail
    nop
    ld $t2, 0($s1)
    dli $t0, 0x5555555566666666
    bne $t2, $t0, fail
    nop
    dli $s3, 0x2A2A2A2A3A3A3A3A
    sd $s3, 0($s0)
    cache 0x05, 0($s1)
    nop
    ld $t2, 0($s1)
    dli $t0, 0x5555555566666666
    bne $t2, $t0, fail
    nop
    ld $t3, 0($s0)
    dli $t0, 0x2A2A2A2A3A3A3A3A
    bne $t3, $t0, fail
    nop
    j PASS
    nop
fail:
    j FAIL
    nop
.end TEST_START
