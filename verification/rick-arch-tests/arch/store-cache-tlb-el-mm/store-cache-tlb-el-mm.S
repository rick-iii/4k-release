# Rick-III arch test case: store-cache-tlb-el-mm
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
    li $sp, (0xBFC0F000)
    li $t0, 0xAB
    sb $t0, 0($sp)
    lbu $t2, 0($sp)
    bne $t2, $t0, fail1
    nop
    li $t0, 0x1234
    sh $t0, 0($sp)
    lhu $t2, 0($sp)
    bne $t2, $t0, fail2
    nop
    li $t0, 0xDEADBEEF
    sw $t0, 0($sp)
    lw $t2, 0($sp)
    bne $t2, $t0, fail3
    nop
    li $s1, (0xBFC0E000)
    li $t0, -7
    sw $t0, 0($s1)
    sync
    lw $t0, 0($s1)
    li $t1, 0x55AA
    bltz $t0, branch_taken
    sd $t1, 8($s1)
    j FAIL
    nop
branch_taken:
    ld $t2, 8($s1)
    bne $t2, $t1, fail4
    nop
    # Test 5: CACHED stores (kseg0 mirror of the boot RAM — dcache
    # write-allocate). Back-to-back stores to CONSECUTIVE 32B lines +
    # a same-line multi-dword store, then loads back. The dcache's
    # write-allocate path (refill tag-write race + store-hold/merge bug)
    # corrupted dhrystone's stack but was never covered by the arch tests
    # (they only stored to kseg1, which bypasses the dcache).
    li $s1, (0x9FC0E000)
    dli $s0, 0xdeadbeefdeadbeef
    sd $s0, 0($s1)
    sd $s0, 32($s1)
    sd $s0, 64($s1)
    sd $s0, 96($s1)
    ld $t2, 0($s1)
    bne $t2, $s0, fail5
    nop
    ld $t2, 32($s1)
    bne $t2, $s0, fail5
    nop
    ld $t2, 64($s1)
    bne $t2, $s0, fail5
    nop
    ld $t2, 96($s1)
    bne $t2, $s0, fail5
    nop
    dli $t0, 0x1111111111111111
    sd $t0, 128($s1)
    dli $t1, 0x2222222222222222
    sd $t1, 136($s1)
    ld $t2, 128($s1)
    bne $t2, $t0, fail5
    nop
    ld $t2, 136($s1)
    bne $t2, $t1, fail5
    nop
    j PASS
    nop
fail1: j FAIL; nop
fail5: j FAIL; nop
fail2: j FAIL; nop
fail3: j FAIL; nop
fail4: j FAIL; nop
.end TEST_START
