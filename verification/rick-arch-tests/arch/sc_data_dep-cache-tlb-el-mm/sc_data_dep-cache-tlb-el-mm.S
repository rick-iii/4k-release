# Rick-III arch test case: sc_data_dep-cache-tlb-el-mm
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
    li $s0, (0xBFC0A000)
    li $s1, (0xBFC0A020)
    li $s2, (0xBFC0A040)
    li $s3, (0xBFC0A060)
    li $t0, 0x11111111
    sw $t0, 0($s0)
    li $t1, 0x22223333
    sw $t1, 0($s1)
    nop
    ll $t2, 0($s0)
    nop
    lw $t0, 0($s1)
    sc $t0, 0($s0)
    lw $t3, 0($s0)
    li $s4, 0x22223333
    bne $t3, $s4, fail1
    nop
    beqz $t0, fail1
    nop
    li $t0, 0x5555aaaa
    sd $t0, 0($s2)
    lui $t1, 0x1122
    ori $t1, $t1, 0x3344
    dsll $t1, $t1, 16
    ori $t1, $t1, 0x5566
    dsll $t1, $t1, 16
    ori $t1, $t1, 0x7788
    sd $t1, 0($s3)
    nop
    lld $t2, 0($s2)
    nop
    ld $t0, 0($s3)
    scd $t0, 0($s2)
    ld $t3, 0($s2)
    bne $t3, $t1, fail2
    nop
    beqz $t0, fail2
    nop
    j PASS
    nop
fail1:
    j FAIL
    nop
fail2:
    j FAIL
    nop
.end TEST_START
