# Rick-III arch test case: dcache_wa_cancel_rlast-cache-tlb-el-mm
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
.ent wa_int_handler
wa_int_handler:
    mtc0 $zero, $11
    lui $s7, 0xBFC0
    addiu $s7, $s7, 0x7020
    li $t8, 0
    sw $t8, 8($s7)
    li $t8, 2
    sw $t8, 16($s7)
    la $t8, wa_int_handler
    sw $t8, 32($s7)
    la $t8, wa_store_site
    li $t9, 0x1FFFFFFF
    and $t8, $t8, $t9
    dmfc0 $k0, $14
    nop
    and $k0, $k0, $t9
    sltu $t9, $k0, $t8
    bne $t9, $zero, wa_skip_store
    nop
    bne $k0, $t8, wa_ret
    nop
wa_skip_store:
    la $t8, resume
    mtc0 $t8, $14
    nop
wa_ret:
    j exc_return
    nop
.end wa_int_handler
define_common_labels
    .set noreorder
    EXC_EXPECT_HANDLER 0, wa_int_handler, 2
    li $sp, 0x9FC0F000
    li $s3, 0
    li $s0, 0x9FC0A000
seed_loop:
    sll $t0, $s3, 5
    addu $s0, $s0, $t0
    addu $t1, $s0, 0x20000000
    li $t2, 0x1000
    addu $t2, $t2, $s3
    sd $t2, 0($t1)
    nop
    li $s0, 0x9FC0A000
    daddiu $s3, $s3, 1
    li $t3, 64
    bne $s3, $t3, seed_loop
    nop
    sync
    nop
    mtc0 $zero, $11
    mfc0 $t0, $12
    nop
    li $t1, 0x00008001
    or $t0, $t0, $t1
    li $t1, 0xFFFFFFFD
    and $t0, $t0, $t1
    mtc0 $t0, $12
    nop
    nop
    li $s3, 0
    li $s1, 8
sweep_loop:
    sll $t0, $s3, 5
    li $s0, 0x9FC0A000
    addu $s0, $s0, $t0
    addu $s6, $s0, 0x20000000
    li $s4, 0x1000
    addu $s4, $s4, $s3
    li $s5, 0xDEAD0000
    addu $s5, $s5, $s3
    mfc0 $t0, $9
    nop
    addu $t0, $t0, $s1
    mtc0 $t0, $11
    nop
    nop
wa_store_site:
    sd $s5, 0($s0)
resume:
    ld $t3, 0($s0)
    bne $t3, $s4, check_marker
    nop
    j next_iter
    nop
check_marker:
    bne $t3, $s5, fail
    nop
    cache 0x01, 0($s6)
    nop
    nop
    sync
    nop
    ld $t3, 0($s6)
    bne $t3, $s5, fail
next_iter:
    daddiu $s3, $s3, 1
    li $t0, 64
    bne $s3, $t0, bump_delta
    nop
    j sweep_done
    nop
bump_delta:
    daddiu $s1, $s1, 1
    li $t0, 64
    bne $s1, $t0, sweep_loop
    nop
sweep_done:
    mfc0 $t0, $12
    nop
    li $t1, 0xFFFFFFFE
    and $t0, $t0, $t1
    mtc0 $t0, $12
    nop
    nop
    j PASS
    nop
fail:
    j FAIL
    nop
.end TEST_START
