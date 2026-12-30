# Rick-III arch test case: mfc0-cache-tlb-el-mm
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
    # Test 1: MFC0 - read CP0 Status register
    mfc0 $t0, $12 # C0_STATUS = reg 12
    # Status should have BEV=1 (bit 22 set by boot — R4400 Fig 5-6:
    # DS[24:16] = {0[24:23], BEV[22], TS[21], SR[20], 0[19], CH[18],
    # CE[17], DE[16]})
    li $t1, 0x00400000
    and $t2, $t0, $t1
    bne $t2, $t1, fail1
    nop
    # Test 2: MTC0 + MFC0 round-trip. Status DS[24:16] = {0[24:23],
    # BEV[22], TS[21] read-only, SR[20], 0[19], CH[18], CE[17], DE[16]}
    # (R4400 Fig 5-6): the two reserved-0 bits and TS must read back
    # zero, so 0x12345678 (bit 21 = TS set) reads back as 0x12145678.
    li $t0, 0x12345678
    mtc0 $t0, $12
    mfc0 $t1, $12
    li $t2, 0x12145678
    bne $t1, $t2, fail2
    nop
    # Test 3: MFC0 PRID (reg 15)
    mfc0 $t0, $15
    # 1 PRId: bits [15:8] = implementation number = 0x04 (revision
    # byte is implementation-specific). Check the type field, not the
    # exact PRId value.
    srl $t1, $t0, 8
    andi $t1, $t1, 0xFF
    li $t2, 0x04
    bne $t1, $t2, fail3
    nop
    j PASS
    nop
fail1: j FAIL; nop
fail2: j FAIL; nop
fail3: j FAIL; nop
.end TEST_START
