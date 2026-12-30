# Rick-III arch test case: got_reloc_loop-cache-tlb-el-mm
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
base_const:
    .quad 0x000000fff0320000
.align 5
orig_tbl:
    .quad 0x0, 0x0, 0x50000, 0x50228, 0x10000, 0x30000, 0x31590, 0x30e10
    .quad 0x31730, 0x313f0, 0x20000, 0x2db68, 0x2db70, 0x2e1b8, 0x309d8, 0x2df28
    .quad 0x30b10, 0x2e058, 0x2def8, 0x30a08, 0x31500, 0x30008, 0x30110, 0x2ff00
    .quad 0x31000, 0x32100, 0x33000, 0x34000, 0x35000, 0x36000, 0x37000, 0x38000
    .quad 0x39000, 0x3a000, 0x3b000, 0x3c000
.align 5
got_tbl:
    .quad 0x0, 0x0, 0x50000, 0x50228, 0x10000, 0x30000, 0x31590, 0x30e10
    .quad 0x31730, 0x313f0, 0x20000, 0x2db68, 0x2db70, 0x2e1b8, 0x309d8, 0x2df28
    .quad 0x30b10, 0x2e058, 0x2def8, 0x30a08, 0x31500, 0x30008, 0x30110, 0x2ff00
    .quad 0x31000, 0x32100, 0x33000, 0x34000, 0x35000, 0x36000, 0x37000, 0x38000
    .quad 0x39000, 0x3a000, 0x3b000, 0x3c000
.text
.globl TEST_START
.ent TEST_START
define_common_labels
TEST_START:
    li $sp, 0xBFC0F000
    li $t0, 0x20000000
    la $s0, got_tbl
    subu $s0, $s0, $t0
    la $s1, orig_tbl
    subu $s1, $s1, $t0
    addiu $s6, $s0, 64
    addiu $s6, $s6, 8192
    la $v1, base_const
    ld $v1, 0($v1)
    sd $v1, 0($s6)
    ld $s4, 0($s6)
    li $a0, 8
    li $s5, 0
    addiu $s2, $s0, 16
    addiu $s3, $s0, 280
round_loop:
    move $v0, $s2
    move $a1, $s3
    ld $s4, 0($s6)
loop:
    ld $a2, 0($v0)
    daddiu $v0, $v0, 8
    daddu $a2, $a2, $s4
    sd $a2, -8($v0)
    bne $v0, $a1, loop
    ld $s4, 0($s6)
    daddu $s5, $s5, $s4
    daddiu $a0, $a0, -1
    bnez $a0, round_loop
    nop
    move $v0, $s2
    move $a1, $s3
    addiu $t2, $s1, 16
verify_loop:
    ld $t0, 0($t2)
    daddu $t0, $t0, $s5
    ld $t1, 0($v0)
    bne $t0, $t1, fail
    nop
    addiu $t2, $t2, 8
    addiu $v0, $v0, 8
    bne $v0, $a1, verify_loop
    nop
    j PASS
    nop
fail:
    j FAIL
    nop
.end TEST_START
