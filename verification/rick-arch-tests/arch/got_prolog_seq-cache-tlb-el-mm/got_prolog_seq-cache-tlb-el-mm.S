# Rick-III arch test case: got_prolog_seq-cache-tlb-el-mm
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
TEST_START:
    li $sp, 0xBFC0F000
    li $s0, 0x8000E000
    dli $t0, 0x000000fff2bc0000
    sd $t0, 0x20($s0)
    dli $t0, 0x000000fff2bd0000
    sd $t0, 0x50($s0)
    dli $t0, 0x1122334455667788
    sd $t0, 0x08($s0)
    sd $t0, 0x18($s0)
    sd $t0, 0x60($s0)
    dli $t0, 0x0000000000000000
    sd $t0, 0x40($s0)
    sync
    nop
    li $2, 1
    beqz $2, skip1
    ld $25, 0x20($s0)
    ld $25, 0x50($s0)
    ld $24, 0x08($s0)
    ld $28, 0x18($s0)
    daddiu $25, $25, -5272
    sd $25, 0x60($s0)
    dli $t0, 0x000000fff2bceb68
    bne $25, $t0, fail
    nop
    ld $t1, 0x60($s0)
    bne $t1, $t0, fail
    nop
    li $s1, 48
round_loop:
    li $s2, 0x8000C040
    ld $t0, 0($s2)
    li $2, 1
    beqz $2, skip2
    ld $25, 0x20($s0)
    ld $25, 0x50($s0)
    ld $24, 0x08($s0)
    ld $28, 0x18($s0)
    daddiu $25, $25, -5272
    sd $25, 0x60($s0)
    dli $t0, 0x000000fff2bceb68
    bne $25, $t0, fail
    nop
    ld $t1, 0x60($s0)
    bne $t1, $t0, fail
    nop
    addiu $s1, $s1, -1
    bnez $s1, round_loop
    nop
    j PASS
    nop
skip1:
    nop
skip2:
    nop
fail:
    j FAIL
    nop
.end TEST_START
