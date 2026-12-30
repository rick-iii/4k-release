# Rick-III arch test case: beq-cache-tlb-el-mm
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
TEST_START:
    # Test 1: BEQ taken when equal (forward branch)
    li $t0, 5
    li $t1, 5
    beq $t0, $t1, test1_ok
    nop
    j FAIL
    nop
test1_ok:
    # Test 2: BEQ not taken when not equal
    li $t0, 5
    li $t1, 6
    beq $t0, $t1, fail1
    nop
    # Test 3: BNE taken when not equal (forward branch)
    li $t0, 5
    li $t1, 6
    bne $t0, $t1, test3_ok
    nop
    j FAIL
    nop
test3_ok:
    # Test 4: BNE not taken when equal
    li $t0, 5
    li $t1, 5
    bne $t0, $t1, fail2
    nop
    .macro BC64_LI64 reg, hi, lo
    li \reg, \hi
    dsll32 \reg, \reg, 0
    li $25, \lo
    dsll32 $25, $25, 0
    dsrl32 $25, $25, 0
    or \reg, \reg, $25
.endm
    .set noreorder
    BC64_LI64 $8, 0x00000000, 0x80000000
    BC64_LI64 $9, 0xFFFFFFFF, 0x80000000
    beq $8, $9, bc64_fail_beq
    nop
    BC64_LI64 $8, 0x12345678, 0x00000001
    BC64_LI64 $9, 0x12345678, 0x00000002
    beq $8, $9, bc64_fail_beq
    nop
    BC64_LI64 $8, 0xDEADBEEF, 0xCAFEBABE
    BC64_LI64 $9, 0xDEADBEEF, 0xCAFEBABE
    beq $8, $9, 1f
    nop
    j bc64_fail_beq
    nop
1:
    .set reorder
    j PASS
    nop
fail1: j FAIL; nop
fail2: j FAIL; nop
bc64_fail_beq: j FAIL
    nop
.end TEST_START
