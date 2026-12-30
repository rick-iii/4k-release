# Rick-III arch test case: mult-cache-tlb-el-mm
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
    # Test 1: MULT 3 * 5 = 15 (signed)
    li $t0, 3
    li $t1, 5
    mult $t0, $t1
    mflo $t2
    li $t3, 15
    bne $t2, $t3, fail1
    nop
    # Test 2: MULT -3 * 5 = -15 (signed)
    li $t0, -3
    li $t1, 5
    mult $t0, $t1
    mflo $t2
    li $t3, -15
    bne $t2, $t3, fail2
    nop
    # Test 3: MULTU 0xFFFFFFFF * 2 = 0x1_FFFFFFFE. 1 App. A (64-bit
    # mode): the 64-bit product is formed from the zero-extended words, then
    # LO = (t31)32||t31...0 and HI = (t63)32||t63...32 — SIGN-EXTENDED
    # 32-bit halves. t[63:32] = 1 -> HI = 1; t[31:0] = 0xFFFFFFFE -> LO =
    # 0xFFFFFFFFFFFFFFFE.
    li $t0, 0xFFFFFFFF
    li $t1, 2
    multu $t0, $t1
    mflo $t2
    mfhi $t3
    li $s4, -2
    bne $t2, $s4, fail3
    nop
    li $s4, 1
    bne $t3, $s4, fail3 # MULTU HI = 1 (sign-extended high word)
    nop
    # Test 4: DIV 15 / 3 = 5 (signed)
    li $t0, 15
    li $t1, 3
    div $t0, $t1
    mflo $t2
    li $t3, 5
    bne $t2, $t3, fail4
    nop
    # Test 5: DIV -15 / 3 = -5 (signed)
    li $t0, -15
    li $t1, 3
    div $t0, $t1
    mflo $t2
    li $t3, -5
    bne $t2, $t3, fail5
    nop
    # Test 6: DIVU 15 / 4 = 3 (unsigned)
    li $t0, 15
    li $t1, 4
    divu $t0, $t1
    mflo $t2
    li $t3, 3
    bne $t2, $t3, fail6
    nop
    # Test 7: DDIVU (64-bit) with a large dividend, MFLO result read AFTER
    # an immediately-following JAL (taken branch). Reproduces the dhrystone
    # "Dhrystones per Second" print failure (the MFLO writeback was lost).
    # The trigger sequence (mirrors dhrystone bfc01340-134c exactly):
    # DDIVU, TEQ, MFLO, JAL
    # with NO instruction between TEQ and MFLO. The TEQ sits in RF for the
    # whole uncached-fetch gap of the MFLO+JAL doubleword (~9 cycles), which
    # false-triggers is_reexec_rf; the registered ctrl_reexec_ex_q then stays
    # high for ONE more cycle — exactly the MFLO's RF residency — and the LSU
    # EX->DF writeback capture (mdu_regwrite_df <= mdu_regwrite_ex, gated on
    # !alu_reexec_ex) drops the MFLO writeback flag permanently.
    # Nops between TEQ and MFLO would absorb the reexec window and mask the
    # bug (the first attempt at this test passed for that reason).
    # pair 1: 200000000000 / 2000000000 = 100
    # pair 2: 200000000000 / 50000000 = 4000
    li $2, 0x2E90EDD0
    dsll $2, $2, 8 # 0x2E90EDD000 = 200000000000
    li $3, 2000000000 # 2e9
    ddivu $zero, $2, $3 # LO = 100
    teq $3, $zero
    mflo $16 # pair 1 read (works in dhrystone)
    li $15, 100
    bne $16, $15, fail7
    nop
    nop # align pair 2: DDIVU at an 8-byte boundary,
                                 # so TEQ is the 2nd word of its doubleword
                                 # and MFLO the 1st word of the next one —
                                 # the TEQ then waits ~9 cycles in RF for the
                                 # MFLO+JAL fetch, false-triggering reexec.
    li $2, 0x2E90EDD0
    dsll $2, $2, 8 # 200000000000
    li $5, 50000000 # 5e7
    ddivu $zero, $2, $5 # LO = 4000
    teq $5, $zero # 2nd word of its doubleword
    mflo $17 # 1st word of next doubleword — WB must survive
    jal 1f # taken branch (like the printf JAL)
    nop
1: li $15, 4000
    bne $17, $15, fail7
    nop
    # Test 8: control — same DDIVU+MFLO but NO taken branch after MFLO
    # (mirrors mult.S tests 1-6, which all pass).
    li $t0, 0x174876E8
    dsll $t0, $t0, 8 # 100000000000
    li $t1, 50000000
    ddivu $zero, $t0, $t1 # LO = 2000
    nop
    mflo $t2
    li $t3, 2000
    bne $t2, $t3, fail8
    nop
    # Test 9: MULT 0x10000 * 0x10000 = 2^32. Product t[63:32] = 1,
    # t[31:0] = 0, so LO = (t31)32||0 = 0 and HI = (t63)32||1 = 1
    # (1 App. A, 64-bit mode: sign-extended halves, NOT the raw halves).
    li $t0, 0x10000
    li $t1, 0x10000
    mult $t0, $t1
    mflo $t2
    mfhi $t3
    bne $t2, $zero, fail9
    nop
    li $s4, 1
    bne $t3, $s4, fail9
    nop
    # Test 10: MULTU 0xFFFFFFFF * 0xFFFFFFFF = 0xFFFFFFFE_00000001.
    # t[31:0] = 1 -> LO = 1; t[63:32] = 0xFFFFFFFE -> HI = 0xFFFFFFFFFFFFFFFE.
    li $t0, 0xFFFFFFFF
    li $t1, 0xFFFFFFFF
    multu $t0, $t1
    mflo $t2
    mfhi $t3
    li $s4, 1
    bne $t2, $s4, fail10
    nop
    li $s4, -2
    bne $t3, $s4, fail10
    nop
    # Test 11: MULT -3 * 0x40000000 = -0xC0000000 (product 0xFFFFFFFF40000000):
    # t[63:32] = 0xFFFFFFFF -> HI = -1; t[31:0] = 0x40000000 (bit31 = 0)
    # -> LO = 0x0000000040000000. NB the 1 loads SIGN-EXTENDED halves:
    # LO is NOT the full 64-bit product (that would be 0xFFFFFFFF40000000).
    li $t0, -3
    li $t1, 0x40000000
    mult $t0, $t1
    mflo $t2
    mfhi $t3
    lui $s4, 0x4000 # 0x40000000 (zero-extended low word)
    bne $t2, $s4, fail11
    nop
    li $s4, -1
    bne $t3, $s4, fail11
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
fail10: j FAIL; nop
fail11: j FAIL; nop
.end TEST_START
