# Rick-III arch test case: branch_likely-cache-tlb-el-mm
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
    li $s0, 0
    beql $zero, $zero, beql_taken
    addiu $s0, $s0, 1
    j fail1
    nop
beql_taken:
    li $t8, 1
    bne $s0, $t8, fail1
    nop
    li $s0, 5
    beql $s0, $zero, fail2
    addiu $s0, $s0, 10
    li $t8, 5
    bne $s0, $t8, fail2
    nop
    li $s0, 0
    li $t0, 1
    li $t1, 2
    bnel $t0, $t1, bnel_taken
    addiu $s0, $s0, 1
    j fail3
    nop
bnel_taken:
    li $t8, 1
    bne $s0, $t8, fail3
    nop
    li $s0, 7
    li $t0, 3
    li $t1, 3
    bnel $t0, $t1, fail4
    addiu $s0, $s0, 10
    li $t8, 7
    bne $s0, $t8, fail4
    nop
    li $s0, 0
    li $t0, -1
    blezl $t0, blezl_taken
    addiu $s0, $s0, 1
    j fail5
    nop
blezl_taken:
    li $t8, 1
    bne $s0, $t8, fail5
    nop
    li $s0, 9
    li $t0, 8
    blezl $t0, fail6
    addiu $s0, $s0, 10
    li $t8, 9
    bne $s0, $t8, fail6
    nop
    li $s0, 0
    li $t0, 6
    bgtzl $t0, bgtzl_taken
    addiu $s0, $s0, 1
    j fail7
    nop
bgtzl_taken:
    li $t8, 1
    bne $s0, $t8, fail7
    nop
    li $s0, 11
    li $t0, -3
    bgtzl $t0, fail8
    addiu $s0, $s0, 10
    li $t8, 11
    bne $s0, $t8, fail8
    nop
    # === Test 9: BLTZL taken (TRUE — rs < 0) — delay slot executes ===
    li $s0, 0
    li $t0, -1
    bltzl $t0, bltzl_taken
    addiu $s0, $s0, 1
    j fail9
    nop
bltzl_taken:
    li $t8, 1
    bne $s0, $t8, fail9
    nop
    # === Test 10: BLTZL not taken (FALSE — rs >= 0) — nullified ===
    li $s0, 7
    li $t0, 0
    bltzl $t0, fail10
    addiu $s0, $s0, 10
    li $t8, 7
    bne $s0, $t8, fail10
    nop
    # === Test 11: BGEZL taken (TRUE — rs >= 0) — delay slot executes ===
    li $s0, 0
    li $t0, 3
    bgezl $t0, bgezl_taken
    addiu $s0, $s0, 1
    j fail11
    nop
bgezl_taken:
    li $t8, 1
    bne $s0, $t8, fail11
    nop
    # === Test 12: BGEZL not taken (FALSE — rs < 0) — nullified ===
    li $s0, 9
    li $t0, -2
    bgezl $t0, fail12
    addiu $s0, $s0, 10
    li $t8, 9
    bne $s0, $t8, fail12
    nop
    # === Test 13: BLTZALL taken (TRUE — rs < 0) — delay slot + link ===
    li $s0, 0
    li $t0, -5
    bltzall $t0, bltzall_taken
    addiu $s0, $s0, 1
    j fail13
    nop
bltzall_taken:
    li $t8, 1
    bne $s0, $t8, fail13
    nop
    # $ra must be set (link value non-zero)
    beq $ra, $zero, fail13a
    nop
    # === Test 14: BLTZALL not taken (FALSE — rs >= 0) — nullified, no link ===
    li $s0, 11
    li $t0, 6
    bltzall $t0, fail14
    addiu $s0, $s0, 10
    li $t8, 11
    bne $s0, $t8, fail14
    nop
    # === Test 15: BGEZALL taken (TRUE — rs >= 0) — delay slot + link ===
    li $s0, 0
    li $t0, 8
    bgezall $t0, bgezall_taken
    addiu $s0, $s0, 1
    j fail15
    nop
bgezall_taken:
    li $t8, 1
    bne $s0, $t8, fail15
    nop
    beq $ra, $zero, fail15a
    nop
    # === Test 16: BGEZALL not taken (FALSE — rs < 0) — nullified ===
    li $s0, 13
    li $t0, -4
    bgezall $t0, fail16
    addiu $s0, $s0, 10
    li $t8, 13
    bne $s0, $t8, fail16
    nop
    # === Test 17: BACKWARD BNEL loop — taken repeatedly, redirect backward ===
    # Mirrors the dhrystone print_unsigned drain loop (bnel s0,s1,loop with
    # the target BEHIND the branch). The IFU has already fetched past the
    # delay slot by the time the taken branch resolves in EX, so the
    # redirect must go backward while wrong-path instructions are in flight.
    # Loop: s0 = count (4 -> 0), s1 = 0 (end marker), s2 = taken count.
    # The delay slot runs ONLY on taken iterations (branch-likely), so it
    # runs 3 times (s0 3,2,1 != 0); the exit iteration (s0==0) nullifies it.
    li $s0, 4
    li $s1, 0
    move $s2, $zero
bwd_loop17:
    addiu $s0, $s0, -1
    bnel $s0, $s1, bwd_loop17
    addiu $s2, $s2, 1
    li $t8, 3
    bne $s2, $t8, fail17
    nop
    bne $s0, $zero, fail17
    nop
    # === Test 18: TAKEN branch-likely, condition from a LOAD (load-use) ===
    # Regression for the dhrystone SoC hang: the benchmark loop had
    # lw a5,8(a0) (condition source)
    # beqzl a5,target (taken: a5==0)
    # lw v1,12(v1) (LOAD delay slot)
    # The BEQZL entered RF on the same cycle the load-use hazard fired
    # (pipe_reexec_rf=1), so the ALU's reexec-hold on
    # alu_ex_branch_taken_q preserved a STALE 0 instead of latching the
    # branch's taken=1.  The branch reached EX as NOT-taken → no redirect
    # to the target (fell into the wrong-path struct copy) and the LOAD
    # delay slot executed anyway, clobbering the base register → the next
    # store went to address 2 → TLBS exception. This test forces the same
    # load-use hazard: the condition comes from a just-loaded register, the
    # delay slot is a LOAD, and the branch must be TAKEN.
    # Set up: mem[0xBFC0F800] = 0 (a5), mem[0xBFC0F810] = 0x5A (delay data).
    li $t0, (0xBFC0F800)
    sd $zero, 0($t0)
    li $t1, 0x5A
    sb $t1, 16($t0)
    lw $t2, 0($t0)
    beql $t2, $zero, bl18_taken
    lbu $t3, 16($t0)
    j fail18
    nop
bl18_taken:
    li $t8, 0x5A
    bne $t3, $t8, fail18
    nop
    # === Test 19: NOT-taken branch-likely, condition from a LOAD ===
    # Same load-use hazard, but the branch must be NOT taken: the delay
    # slot LOAD must be NULLIFIED (no $t3 update), execution continues at
    # PC+8. Guards the nullify side against the same stale-hold bug
    # (a stale taken=1 would wrongly execute the delay slot).
    li $t0, (0xBFC0F800)
    li $t1, 1
    sb $t1, 0($t0)
    li $t3, 0x11
    lw $t2, 0($t0)
    beql $t2, $zero, fail19
    lbu $t3, 16($t0)
    li $t8, 0x11
    bne $t3, $t8, fail19
    nop
    # === Test 20: NOT-taken branch-likely — STORE in the nullified slot ===
    # A nullified delay slot must have NO side effects. A STORE is the only
    # architecturally visible one (GPR writes are covered above), and it is
    # the side effect that matters most here: the nullification is applied at
    # the RF stage, so any change that lets the slot reach EX (e.g. squashing
    # RF in place while the IS copy of the slot is left alive) silently
    # writes memory.
    li $t0, (0xBFC0F800)
    li $t1, 0x5A
    sd $t1, 24($t0)
    li $t2, 1
    beql $t2, $zero, fail20
    sd $zero, 24($t0)
    ld $t3, 24($t0)
    li $t8, 0x5A
    bne $t3, $t8, fail20
    nop
    # === Test 21: back-to-back nullifies (PC+8 is another branch-likely) ===
    # Two consecutive NOT-taken branch-likely instructions with STORE delay
    # slots: the first nullify's fall-through (PC+8) is itself a nullified
    # branch. Both slots must be killed and both stores must be suppressed.
    li $t0, (0xBFC0F800)
    li $t1, 0x11
    sd $t1, 32($t0)
    li $s0, 3
    li $t2, 1
    beql $t2, $zero, fail21
    sd $zero, 32($t0)
    beql $t2, $zero, fail21
    sd $zero, 32($t0)
    ld $t3, 32($t0)
    li $t8, 0x11
    bne $t3, $t8, fail21
    nop
    li $t8, 3
    bne $s0, $t8, fail21
    nop
    li $s4, 1
    li $s5, -1
    EXC_EXPECT 13
1: beql $zero, $zero, 2f
    tgei $zero, 0
2:
    EXC_EXPECT 13
1: bnel $zero, $s4, 2f
    tgei $zero, 0
2:
    EXC_EXPECT 13
1: blezl $zero, 2f
    tgei $zero, 0
2:
    EXC_EXPECT 13
1: bgtzl $s4, 2f
    tgei $zero, 0
2:
    EXC_EXPECT 13
1: bltzl $s5, 2f
    tgei $zero, 0
2:
    EXC_EXPECT 13
1: bgezl $zero, 2f
    tgei $zero, 0
2:
    EXC_EXPECT 13
1: bltzall $s5, 2f
    tgei $zero, 0
2:
    EXC_EXPECT 13
1: bgezall $zero, 2f
    tgei $zero, 0
2:
    li $s4, 1
    li $s5, -1
    beql $zero, $s4, 2f
    tgei $zero, 0
2:
    bnel $zero, $zero, 2f
    tgei $zero, 0
2:
    blezl $s4, 2f
    tgei $zero, 0
2:
    bgtzl $zero, 2f
    tgei $zero, 0
2:
    bltzl $zero, 2f
    tgei $zero, 0
2:
    bgezl $s5, 2f
    tgei $zero, 0
2:
    bltzall $zero, 2f
    tgei $zero, 0
2:
    bgezall $s5, 2f
    tgei $zero, 0
2:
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
    BC64_LI64 $9, 0x00000001, 0x80000000
    li $16, 0
    beql $8, $9, bc64_fail_likely
    addiu $16, $16, 1
    nop
    bne $16, $0, bc64_fail_likely
    nop
    bnel $8, $9, 1f
    addiu $16, $16, 1
    j bc64_fail_likely
    nop
1:
    li $17, 1
    bne $16, $17, bc64_fail_likely
    nop
    BC64_LI64 $8, 0x00000000, 0x80000000
    li $16, 0
    bltzl $8, bc64_fail_likely
    addiu $16, $16, 1
    nop
    bne $16, $0, bc64_fail_likely
    nop
    BC64_LI64 $8, 0xFFFFFFFF, 0x80000000
    bltzl $8, 2f
    addiu $16, $16, 1
    j bc64_fail_likely
    nop
2:
    li $17, 1
    bne $16, $17, bc64_fail_likely
    nop
    BC64_LI64 $8, 0xFFFFFFFF, 0x80000000
    li $16, 0
    bgezl $8, bc64_fail_likely
    addiu $16, $16, 1
    nop
    bne $16, $0, bc64_fail_likely
    nop
    BC64_LI64 $8, 0x00000000, 0x80000000
    bgezl $8, 3f
    addiu $16, $16, 1
    j bc64_fail_likely
    nop
3:
    li $17, 1
    bne $16, $17, bc64_fail_likely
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
fail12: j FAIL; nop
fail13: j FAIL; nop
fail13a: j FAIL; nop
fail14: j FAIL; nop
fail15: j FAIL; nop
fail15a: j FAIL; nop
fail16: j FAIL; nop
fail17: j FAIL; nop
fail18: j FAIL; nop
fail19: j FAIL; nop
fail20: j FAIL; nop
fail21: j FAIL; nop
bc64_fail_likely: j FAIL
    nop
.end TEST_START
