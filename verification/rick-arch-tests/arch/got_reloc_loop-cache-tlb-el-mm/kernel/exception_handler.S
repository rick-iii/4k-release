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
.section .text.exception_refill, "ax", @progbits
.global exc_tlb_refill_vec
exc_tlb_refill_vec:
    j exc_tlb_refill
    nop
    .org 0x80
.global exc_xtlb_refill_vec
exc_xtlb_refill_vec:
    nop
    nop
    lui $k1, 0xBFC0
    addiu $k1, $k1, 0x700C
    sw $zero, 0($k1)
    nop
    j exc_tlb_refill
    nop
    .org 0x178
.section .text.exception_general, "ax", @progbits
.align 5
.global exception_vector
.global exc_tlb_refill
.global exc_int
.global exc_mode_violation
.global exc_syscall_break
.global exc_ovf
.global exc_return
exception_vector:
    nop
    mfc0 $k0, $13
    nop
    lui $t0, 0xBFC0
    addiu $t0, $t0, 0x7030
    lw $t1, 0($t0)
    beqz $t1, 1f
    nop
    j exc_diag
    nop
1:
    srl $k1, $k0, 2
    andi $k1, $k1, 0x1F
    beqz $k1, exc_int
    nop
    li $k0, 1
    beq $k1, $k0, exc_mod_cow
    nop
    addiu $k0, $k1, -2
    sltiu $k0, $k0, 2
    beqz $k0, 2f
    nop
    lui $k0, 0xBFC0
    addiu $k0, $k0, 0x700C
    lw $k1, 0($k0)
    addiu $k1, $k1, 1
    sw $k1, 0($k0)
    j exc_tlb_refill
    nop
2:
    addiu $k0, $k1, -4
    sltiu $k0, $k0, 2
    bnez $k0, exc_mode_violation
    nop
    addiu $k0, $k1, -8
    sltiu $k0, $k0, 2
    bnez $k0, exc_syscall_break
    nop
    li $k0, 10
    beq $k1, $k0, exc_mode_violation
    nop
    li $k0, 11
    beq $k1, $k0, exc_mode_violation
    nop
    li $k0, 12
    beq $k1, $k0, exc_ovf
    nop
    j FAIL
    nop
exc_int:
    lui $k0, 0xBFC0
    addiu $k0, $k0, 0x7000
    lw $k1, 0($k0)
    addiu $k1, $k1, 1
    sw $k1, 0($k0)
    j exc_return
    nop
exc_tlb_refill:
    lui $k0, 0xBFC0
    addiu $k0, $k0, 0x7008
    lw $k1, 0($k0)
    addiu $k1, $k1, 1
    sw $k1, 0($k0)
    li $k0, 47
    mtc0 $k0, $0
    dmfc0 $k0, $8
    nop
    mfc0 $k1, $10
    nop
    dsrl $k0, $k0, 13
    dsll $k0, $k0, 13
    andi $k1, $k1, 0x1FF
    or $k0, $k0, $k1
    ori $k0, $k0, 0x1
    mtc0 $k0, $10
    li $k0, 0x7F021E
    mtc0 $k0, $2
    li $k0, 0x7F025E
    mtc0 $k0, $3
    nop
    tlbwi
    j exc_return
    nop
.global exc_mod_cow
exc_mod_cow:
    dmfc0 $k0, $8
    nop
    mfc0 $k1, $10
    nop
    dsrl $k0, $k0, 13
    dsll $k0, $k0, 13
    andi $k1, $k1, 0x1FF
    or $k0, $k0, $k1
    ori $k0, $k0, 0x1
    mtc0 $k0, $10
    nop
    tlbp
    nop
    mfc0 $k0, $2
    nop
    ori $k0, $k0, 0x4
    mtc0 $k0, $2
    mfc0 $k0, $3
    nop
    ori $k0, $k0, 0x4
    mtc0 $k0, $3
    nop
    tlbwi
    j exc_return
    nop
exc_mode_violation:
    lui $k0, 0xBFC0
    addiu $k0, $k0, 0x7010
    lw $k1, 0($k0)
    beqz $k1, exc_fail
    nop
    addiu $k1, $k1, 1
    sw $k1, 0($k0)
    mfc0 $k0, $12
    nop
    li $k1, 0xFFFFFFE7
    and $k0, $k0, $k1
    mtc0 $k0, $12
    j exc_skip_eret
    nop
exc_syscall_break:
    j exc_skip_eret
    nop
exc_ovf:
    j exc_skip_eret
    nop
exc_diag:
    srl $k1, $k0, 2
    andi $k1, $k1, 0x1F
    lui $k0, 0xBFC0
    addiu $k0, $k0, 0x7020
    lw $t0, 8($k0)
    bne $t0, $k1, exc_fail
    nop
    lw $t1, 16($k0)
    andi $t2, $t1, 1
    beqz $t2, 30f
    nop
    dmfc0 $t2, $14
    nop
    li $t0, 0x1FFFFFFF
    and $t2, $t2, $t0
    lw $t1, 0($k0)
    and $t1, $t1, $t0
    bne $t1, $t2, exc_fail
    nop
30:
    li $t2, 3
    bne $t1, $t2, 40f
    nop
    mfc0 $t2, $8
    nop
    lw $t0, 24($k0)
    bne $t0, $t2, exc_fail
    nop
40:
    lw $t0, 32($k0)
    beqz $t0, 50f
    nop
    sw $zero, 16($k0)
    jr $t0
    nop
50:
    sw $zero, 16($k0)
    j exc_skip_eret
    nop
exc_fail:
    j FAIL
    nop
.global exc_skip_eret
exc_skip_eret:
    dmfc0 $k0, $14
    nop
    mfc0 $k1, $13
    srl $k1, $k1, 31
    beqz $k1, 1f
    nop
    daddiu $k0, $k0, 8
    j 2f
    nop
1: daddiu $k0, $k0, 4
2: mtc0 $k0, $14
    j exc_return
    nop
exc_return:
    eret
    nop
