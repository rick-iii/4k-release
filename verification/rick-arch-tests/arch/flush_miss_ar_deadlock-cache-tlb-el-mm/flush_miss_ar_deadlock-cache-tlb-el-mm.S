# Rick-III arch test case: flush_miss_ar_deadlock-cache-tlb-el-mm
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
.set mips3
.text
.globl TEST_START
.ent TEST_START
define_common_labels
    .set noreorder
    li $sp, 0xBFC0F000
    li $s0, 0xA0020000
    sd $zero, 0($s0)
    EXC_EXPECT_HANDLER 0, flush_int_handler, 2
    mfc0 $k0, $12
    nop
    li $k1, 0x00008001
    or $k0, $k0, $k1
    li $k1, 0xFFFFFFFD
    and $k0, $k0, $k1
    mtc0 $k0, $12
    nop
    nop
    mtc0 $zero, $9
    nop
    li $k0, 25
    mtc0 $k0, $11
    nop
    li $s1, 0x8000A040
    li $s2, 0x8000C040
    li $s3, 0xA0008000
    li $s4, 10
loop:
    sd $zero, 0($s3)
    nop
    nop
    nop
    nop
    ld $t0, 0($s1)
    ld $t1, 0($s2)
    ld $t2, 0($s1)
    ld $t3, 0($s2)
    daddiu $s4, $s4, -1
    bnez $s4, loop
    nop
    mfc0 $k0, $9
    nop
    lui $k1, 0x0FFF
    addu $k0, $k0, $k1
    mtc0 $k0, $11
    nop
    nop
    mfc0 $k0, $12
    nop
    li $k1, 0xFFFFFFFE
    and $k0, $k0, $k1
    mtc0 $k0, $12
    nop
    nop
    j PASS
    nop
.ent flush_int_handler
flush_int_handler:
    lui $k1, 0xA002
    ld $k0, 0($k1)
    daddiu $k0, $k0, 1
    sd $k0, 0($k1)
    li $k0, -1
    mtc0 $k0, $11
    nop
    j exc_return
    nop
.end flush_int_handler
.end TEST_START
