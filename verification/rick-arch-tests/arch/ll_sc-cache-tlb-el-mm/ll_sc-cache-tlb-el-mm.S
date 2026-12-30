# Rick-III arch test case: ll_sc-cache-tlb-el-mm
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
    li $sp, (0xBFC0F000)
    li $s0, (0xBFC08000)
    li $t0, 0x1111
    sw $t0, 0($s0)
    ll $t1, 0($s0)
    nop
    li $t2, 0x2222
    or $t3, $t2, $zero
    sc $t3, 0($s0)
    beq $t3, $zero, fail1
    nop
    lw $t0, 0($s0)
    li $t1, 0x2222
    bne $t0, $t1, fail2
    nop
    li $t0, 0x3333
    or $t1, $t0, $zero
    sc $t1, 0($s0)
    bne $t1, $zero, fail3
    nop
    li $t0, 0xABCD
    sw $t0, 0($s0)
    ll $t1, 0($s0)
    bne $t1, $t0, fail4
    nop
    li $t0, 100
    sw $t0, 0($s0)
    li $s1, 0
retry_loop:
    ll $t1, 0($s0)
    addiu $t2, $t1, 1
    or $t3, $t2, $zero
    sc $t3, 0($s0)
    beql $t3, $zero, retry_loop
    nop
    lw $t0, 0($s0)
    li $t1, 101
    bne $t0, $t1, fail5
    nop
    li $t0, (0xBFC09000)
    li $t1, 0x12345678
    sw $t1, 0($t0)
    sd $t0, (0xBFC09020) # pointer slot
    ld $t0, (0xBFC09020) # load1: $t0 = 0xBFC09000
    ll $t0, 0($t0) # LL with base == dest
    li $t1, 0x12345678
    bne $t0, $t1, fail6
    nop
    lui $t1, 0xAABB
    ori $t1, $t1, 0xCCDD
    dsll $t1, $t1, 16
    ori $t1, $t1, 0xEEFF
    dsll $t1, $t1, 16
    ori $t1, $t1, 0x1234
    li $t0, (0xBFC09100)
    sd $t1, 0($t0)
    sd $t0, (0xBFC09120) # pointer slot
    ld $t0, (0xBFC09120) # load1: $t0 = 0xBFC09100
    lld $t0, 0($t0) # LLD with base == dest
    bne $t0, $t1, fail7
    nop
    li $t0, (0xBFC09200)
    li $t1, 0x77777777
    sw $t1, 0($t0)
    ll $t1, 0($t0) # set link bit
    nop
    sd $t0, (0xBFC09220) # pointer slot
    ld $t0, (0xBFC09220) # load1: $t0 = 0xBFC09200
    sc $t0, 0($t0) # SC with base == dest
    bne $t0, $zero, 1f # SC must return 1 (link bit set)
    nop
    j fail8
    nop
1: lw $t0, (0xBFC09200)
    li $t1, (0xBFC09200)
    bne $t0, $t1, fail8 # mem must now hold the stored pointer
    nop
    li $t0, (0xBFC09300)
    li $t1, 0x55555555
    sw $t1, 0($t0)
    ll $t1, 0($t0) # set link bit (LL, not LLD, is fine)
    nop
    sd $t0, (0xBFC09320) # pointer slot
    ld $t0, (0xBFC09320) # load1: $t0 = 0xBFC09300
    scd $t0, 0($t0) # SCD with base == dest
    bne $t0, $zero, 1f # SCD must return 1 (link bit set)
    nop
    j fail9
    nop
1: ld $t0, (0xBFC09300)
    li $t1, (0xBFC09300)
    bne $t0, $t1, fail9 # mem must now hold the stored pointer
    nop
    j PASS
    nop
fail1: j FAIL; nop
fail2: j FAIL; nop
fail3: j FAIL; nop
fail4: j FAIL; nop
fail5: j FAIL; nop
fail6: j FAIL; nop
fail7: j FAIL; nop
fail8: j FAIL; nop
fail9: j FAIL; nop
.end TEST_START
