# Rick-III arch test case: cacheop-cache-tlb-el-mm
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
    li $sp, 0xBFC0F000
    li $t0, 0x1FC0080
    mtc0 $t0, $28
    nop
    nop
    nop
    li $s0, 0x9FC00100
    cache 0x09, 0($s0)
    nop
    nop
    cache 0x05, 0($s0)
    nop
    nop
    mfc0 $t1, $28
    nop
    li $t2, 0x1FC0080
    bne $t1, $t2, fail1
    nop
    cache 0x01, 0($s0)
    nop
    nop
    cache 0x05, 0($s0)
    nop
    nop
    mfc0 $t1, $28
    nop
    andi $t2, $t1, 0xC0
    bnez $t2, fail2
    nop
    li $t0, 0xDEADBEEF
    sd $t0, 0x9FC00100
    ld $t1, 0x9FC00100
    cache 0x01, 0($s0)
    nop
    nop
    ld $t2, 0xBFC00100
    bne $t0, $t2, fail3
    nop
    li $t0, 0xCAFEBABE
    sd $t0, 0x9FC00100
    cache 0x15, 0($s0)
    nop
    nop
    ld $t2, 0xBFC00100
    bne $t0, $t2, fail4
    nop
    li $t0, 0x12345678
    sd $t0, 0x9FC00100
    cache 0x11, 0($s0)
    nop
    nop
    cache 0x05, 0($s0)
    nop
    nop
    mfc0 $t1, $28
    nop
    andi $t2, $t1, 0xC0
    bnez $t2, fail5
    nop
    li $t0, 0x1FC0080
    mtc0 $t0, $28
    nop
    nop
    nop
    cache 0x08, 0($s0)
    nop
    nop
    cache 0x04, 0($s0)
    nop
    nop
    mfc0 $t1, $28
    nop
    li $t2, 0x1FC0080
    bne $t1, $t2, fail6
    nop
    li $t0, 0x1FC0080
    mtc0 $t0, $28
    nop
    nop
    nop
    cache 0x08, 0($s0)
    nop
    nop
    cache 0x10, 0($s0)
    nop
    nop
    cache 0x04, 0($s0)
    nop
    nop
    mfc0 $t1, $28
    nop
    andi $t2, $t1, 0xC0
    bnez $t2, fail6b
    nop
    cache 0x00, 0($s0)
    nop
    nop
    cache 0x04, 0($s0)
    nop
    nop
    mfc0 $t1, $28
    nop
    andi $t2, $t1, 0xC0
    bnez $t2, fail7
    nop
    li $t0, 0xA5A5A5A5
    sd $t0, 0x9FC00100
    cache 0x0D, 0($s0)
    nop
    nop
    ld $t1, 0x9FC00100
    bne $t0, $t1, fail8
    nop
    cache 0x05, 0($s0)
    nop
    nop
    mfc0 $t1, $28
    nop
    andi $t2, $t1, 0xC0
    li $t3, 0xC0
    bne $t2, $t3, fail8b
    nop
    cache 0x01, 0($s0)
    nop
    nop
    cache 0x0D, 0($s0)
    nop
    nop
    cache 0x05, 0($s0)
    nop
    nop
    mfc0 $t1, $28
    nop
    li $t2, 0x1FC00C0
    bne $t1, $t2, fail9
    nop
    li $t0, 0x11223344
    sd $t0, 0x9FC00100
    cache 0x0D, 0x9FD00100
    nop
    nop
    ld $t1, 0xBFC00100
    bne $t0, $t1, fail10
    nop
    cache 0x05, 0($s0)
    nop
    nop
    mfc0 $t1, $28
    nop
    li $t2, 0x1FD00C0
    bne $t1, $t2, fail10b
    nop
    cache 0x00, 0($s0)
    nop
    nop
    cache 0x14, 0($s0)
    nop
    nop
    cache 0x04, 0($s0)
    nop
    nop
    mfc0 $t1, $28
    nop
    li $t2, 0x1FC0080
    bne $t1, $t2, fail11
    nop
    j PASS
    nop
fail1: j FAIL; nop
fail2: j FAIL; nop
fail3: j FAIL; nop
fail4: j FAIL; nop
fail5: j FAIL; nop
fail6: j FAIL; nop
fail6b: j FAIL; nop
fail7: j FAIL; nop
fail8: j FAIL; nop
fail8b: j FAIL; nop
fail9: j FAIL; nop
fail10: j FAIL; nop
fail10b: j FAIL; nop
fail11: j FAIL; nop
.end TEST_START
