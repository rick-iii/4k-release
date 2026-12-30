# Rick-III arch test case: flush_store_leak-cache-tlb-el-mm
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
    li $k0, 40
    mtc0 $k0, $0
    li $k0, 0x7F009A
    mtc0 $k0, $2
    li $k0, 0x7F00DA
    mtc0 $k0, $3
    li $k0, 0x20001
    mtc0 $k0, $10
    tlbwi
    nop
    li $a0, 0x9FC02000
    ld $t2, 0($a0)
    li $a1, 0x9FC02400
    dli $t0, 0x1111111122222222
    sd $t0, 0($a1)
    ld $t1, 0($a1)
    dli $t2, 0x1111111122222222
    bne $t1, $t2, fail
    nop
    li $s0, 0x20000
    la $s2, resume
    dli $t3, 0xDDDDEEEEFFFF0000
    EXC_EXPECT_HANDLER 1, mod_skip, 2
    sw $zero, 0($s0)
    sd $t3, 0($a1)
    nop
    nop
resume:
    ld $s3, 0($a1)
    dli $t2, 0x1111111122222222
    bne $s3, $t2, fail
    nop
    li $a2, 0xA0002000
    dli $t0, 0x5555666677778888
    sd $t0, 0($a2)
    sync
    nop
    la $s2, resume2
    EXC_EXPECT_HANDLER 1, mod_skip2, 2
    sw $zero, 0($s0)
    sd $t3, 0($a2)
    nop
    nop
resume2:
    sync
    nop
    ld $s3, 0($a2)
    dli $t2, 0x5555666677778888
    bne $s3, $t2, fail
    nop
    j PASS
    nop
mod_skip:
    mtc0 $s2, $14
    nop
    eret
    nop
mod_skip2:
    mtc0 $s2, $14
    nop
    eret
    nop
fail:
    j FAIL
    nop
.end TEST_START
