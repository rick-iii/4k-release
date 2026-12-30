# Rick-III arch test case: fadd-fpu-nocache-tlb-be-mm
# Configuration: caches off, TLB on, endian BE, mode machine, FPU yes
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
.altmacro
.eqv STATUS_CU1, 0x20000000
.eqv STATUS_FR, 0x04000000
.eqv STATUS_CU1_FR, 0x24000000
.eqv FCSR_RM_RN, 0x0
.eqv FCSR_RM_RZ, 0x1
.eqv FCSR_RM_RP, 0x2
.eqv FCSR_RM_RM, 0x3
.eqv FCSR_FLAG_V, 0x40
.eqv FCSR_FLAG_Z, 0x20
.eqv FCSR_FLAG_O, 0x10
.eqv FCSR_FLAG_U, 0x08
.eqv FCSR_FLAG_I, 0x04
.eqv FCSR_EN_V, 0x800
.eqv FCSR_EN_Z, 0x400
.eqv FCSR_EN_O, 0x200
.eqv FCSR_EN_U, 0x100
.eqv FCSR_EN_I, 0x80
.eqv FCSR_CAUSE_E, 0x20000
.eqv FCSR_CAUSE_V, 0x10000
.eqv FCSR_CAUSE_Z, 0x8000
.eqv FCSR_CAUSE_O, 0x4000
.eqv FCSR_CAUSE_U, 0x2000
.eqv FCSR_CAUSE_I, 0x1000
.eqv FCSR_C, 0x800000
.eqv FCSR_FS, 0x1000000
.eqv FCSR_LOW_MASK, 0x3F07F
.macro MFC1 rd, fs
    .word 0x44000000 | (\rd << 16) | (\fs << 11)
.endm
.macro CFC1 rd, fcr
    .word 0x44400000 | (\rd << 16) | (\fcr << 11)
.endm
.macro MTC1 rd, fs
    .word 0x44800000 | (\rd << 16) | (\fs << 11)
.endm
.macro CTC1 rd, fcr
    .word 0x44C00000 | (\rd << 16) | (\fcr << 11)
.endm
.macro fpu_enable
    mfc0 $t3, $12
    li $t1, STATUS_CU1_FR
    or $t3, $t3, $t1
    mtc0 $t3, $12
    nop
    nop
    nop
    nop
.endm
.macro fpu_enable_fr0
    mfc0 $t3, $12
    li $t1, STATUS_CU1
    or $t3, $t3, $t1
    li $t1, ~STATUS_FR
    and $t3, $t3, $t1
    mtc0 $t3, $12
    nop
    nop
    nop
    nop
.endm
.macro FCSR_SET val
    li $t9, \val
    CTC1 25, 31
    nop
.endm
.macro fpu_reset_fcsr
    CTC1 0, 31
    nop
.endm
.macro FCSR_EXPECT exp, fail:vararg
    CFC1 25, 31
    li $t8, \exp
    xor $t8, $t8, $t9
    li $t0, FCSR_LOW_MASK
    and $t8, $t8, $t0
.ifnb \fail
    bne $t8, $zero, \fail
    nop
.else
    beq $t8, $zero, 88f
    nop
    j FAIL
    nop
88:
.endif
.endm
.macro FCSR_CAUSE_EXPECT exp, fail:vararg
    CFC1 25, 31
    nop
    srl $t8, $t9, 12
    andi $t8, $t8, 0x3F
    li $t0, \exp
.ifnb \fail
    bne $t8, $t0, \fail
    nop
.else
    beq $t8, $t0, 88f
    nop
    j FAIL
    nop
88:
.endif
.endm
.macro FCSR_FLAG_EXPECT exp, fail:vararg
    CFC1 25, 31
    nop
    srl $t8, $t9, 2
    andi $t8, $t8, 0x1F
    li $t0, \exp
.ifnb \fail
    bne $t8, $t0, \fail
    nop
.else
    beq $t8, $t0, 88f
    nop
    j FAIL
    nop
88:
.endif
.endm
.macro LDS fpr, label
    dla $t9, \label
    lwc1 $f\fpr, 0($t9)
.endm
.macro LDD fpr, label
    dla $t9, \label
    ldc1 $f\fpr, 0($t9)
.endm
.macro LDI fpr, val
    li $t9, \val
    MTC1 25, \fpr
    nop
.endm
.macro LDID fpr, hi, lo
    li $t9, \hi
    dsll $t9, $t9, 32
    li $t0, \lo
    dsll $t0, $t0, 32
    dsrl $t0, $t0, 32
    or $t9, $t9, $t0
    dmtc1 $t9, $f\fpr
    nop
.endm
.macro CHECK_SRESULT fpr, exp, fail
    MFC1 25, \fpr
    li $t0, \exp
    bne $t9, $t0, \fail
    nop
.endm
.macro CHECK_DRESULT fpr, dbl, fail
    dmfc1 $t9, $f\fpr
    dla $t0, \dbl
    ld $t1, 0($t0)
    bne $t9, $t1, \fail
    nop
.endm
.set mips3
.set hardfloat
.macro ADD_CHECK a, b, rm, exp, cause, fail
    FCSR_SET \rm
    LDI 2, \a
    LDI 4, \b
    add.s $f6, $f2, $f4
    CHECK_SRESULT 6, \exp, \fail
    FCSR_EXPECT \cause, \fail
.endm
.section .rodata
.balign 8
d_1_0: .dword 0x3FF0000000000000
d_2_0: .dword 0x4000000000000000
d_2_0_o: .dword 0x4000000000000000
d_m1_0: .dword 0xBFF0000000000000
d_1_5: .dword 0x3FF8000000000000
d_2_25: .dword 0x4002000000000000
d_3_75: .dword 0x400E000000000000
d_pos0: .dword 0x0000000000000000
d_neg0: .dword 0x8000000000000000
d_inf: .dword 0x7FF0000000000000
d_neginf: .dword 0xFFF0000000000000
d_infsum: .dword 0x7FF0000000000000
d_ovfinf: .dword 0x7FF0000000000000
d_maxnorm: .dword 0x7FEFFFFFFFFFFFFF
d_qnan: .dword 0x7FF0000000000001
d_snan: .dword 0x7FF8000000000001
d_minsub: .dword 0x0000000000000001
.text
.globl TEST_START
.ent TEST_START
define_common_labels
TEST_START:
    fpu_enable
    fpu_reset_fcsr
    ADD_CHECK 0x3F800000, 0x3F800000, FCSR_RM_RN, 0x40000000, 0, fail_add1
    ADD_CHECK 0x40000000, 0x40400000, FCSR_RM_RN, 0x40A00000, 0, fail_add1 # 2+3=5
    ADD_CHECK 0x3F800000, 0xBF800000, FCSR_RM_RN, 0x00000000, 0, fail_add2 # 1+(-1)=+0
    ADD_CHECK 0x3F800000, 0xBF800000, FCSR_RM_RM, 0x80000000, FCSR_RM_RM, fail_add2 # RM -> -0
    ADD_CHECK 0x80000000, 0x80000000, FCSR_RM_RN, 0x80000000, 0, fail_add2 # (-0)+(-0)=-0
    ADD_CHECK 0x00000000, 0x00000000, FCSR_RM_RN, 0x00000000, 0, fail_add2 # (+0)+(+0)=+0
    ADD_CHECK 0x80000000, 0x00000000, FCSR_RM_RN, 0x00000000, 0, fail_add2 # (-0)+(+0)=+0 (RN)
    ADD_CHECK 0x80000000, 0x00000000, FCSR_RM_RP, 0x00000000, FCSR_RM_RP, fail_add2 # +0 (RP)
    ADD_CHECK 0x80000000, 0x00000000, FCSR_RM_RM, 0x80000000, FCSR_RM_RM, fail_add2 # -0 (RM)
    ADD_CHECK 0x3F800000, 0x32800000, FCSR_RM_RN, 0x3F800000, FCSR_CAUSE_I | FCSR_FLAG_I | FCSR_RM_RN, fail_add3
    ADD_CHECK 0x3F800000, 0x32800000, FCSR_RM_RZ, 0x3F800000, FCSR_CAUSE_I | FCSR_FLAG_I | FCSR_RM_RZ, fail_add3
    ADD_CHECK 0x3F800000, 0x32800000, FCSR_RM_RM, 0x3F800000, FCSR_CAUSE_I | FCSR_FLAG_I | FCSR_RM_RM, fail_add3
    ADD_CHECK 0x3F800000, 0x32800000, FCSR_RM_RP, 0x3F800001, FCSR_CAUSE_I | FCSR_FLAG_I | FCSR_RM_RP, fail_add3
    ADD_CHECK 0x3F800000, 0x33800000, FCSR_RM_RN, 0x3F800000, FCSR_CAUSE_I | FCSR_FLAG_I | FCSR_RM_RN, fail_add3
    ADD_CHECK 0x3F800000, 0x33800000, FCSR_RM_RZ, 0x3F800000, FCSR_CAUSE_I | FCSR_FLAG_I | FCSR_RM_RZ, fail_add3
    ADD_CHECK 0x3F800000, 0x33800000, FCSR_RM_RM, 0x3F800000, FCSR_CAUSE_I | FCSR_FLAG_I | FCSR_RM_RM, fail_add3
    ADD_CHECK 0x3F800000, 0x33800000, FCSR_RM_RP, 0x3F800001, FCSR_CAUSE_I | FCSR_FLAG_I | FCSR_RM_RP, fail_add3
    ADD_CHECK 0x3F800001, 0x33800000, FCSR_RM_RN, 0x3F800002, FCSR_CAUSE_I | FCSR_FLAG_I | FCSR_RM_RN, fail_add3
    ADD_CHECK 0x3F800001, 0x33800000, FCSR_RM_RZ, 0x3F800001, FCSR_CAUSE_I | FCSR_FLAG_I | FCSR_RM_RZ, fail_add3
    ADD_CHECK 0x3F800001, 0x33800000, FCSR_RM_RP, 0x3F800002, FCSR_CAUSE_I | FCSR_FLAG_I | FCSR_RM_RP, fail_add3
    ADD_CHECK 0x7F7FFFFF, 0x7F7FFFFF, FCSR_RM_RN, 0x7F800000, FCSR_CAUSE_O | FCSR_CAUSE_I | FCSR_FLAG_O | FCSR_FLAG_I | FCSR_RM_RN, fail_add4
    ADD_CHECK 0x7F7FFFFF, 0x7F7FFFFF, FCSR_RM_RZ, 0x7F7FFFFF, FCSR_CAUSE_O | FCSR_CAUSE_I | FCSR_FLAG_O | FCSR_FLAG_I | FCSR_RM_RZ, fail_add4
    ADD_CHECK 0x7F7FFFFF, 0x7F7FFFFF, FCSR_RM_RP, 0x7F800000, FCSR_CAUSE_O | FCSR_CAUSE_I | FCSR_FLAG_O | FCSR_FLAG_I | FCSR_RM_RP, fail_add4
    ADD_CHECK 0x7F7FFFFF, 0x7F7FFFFF, FCSR_RM_RM, 0x7F7FFFFF, FCSR_CAUSE_O | FCSR_CAUSE_I | FCSR_FLAG_O | FCSR_FLAG_I | FCSR_RM_RM, fail_add4
    ADD_CHECK 0x7F800000, 0x3F800000, FCSR_RM_RN, 0x7F800000, 0, fail_add5 # Inf+1=Inf
    ADD_CHECK 0x7F800000, 0x7F800000, FCSR_RM_RN, 0x7F800000, 0, fail_add5 # Inf+Inf
    ADD_CHECK 0xFF800000, 0xFF800000, FCSR_RM_RN, 0xFF800000, 0, fail_add5 # -Inf + -Inf
    FCSR_SET FCSR_RM_RN
    LDI 2, 0x7F800000
    LDI 4, 0xFF800000
    add.s $f6, $f2, $f4
    MFC1 20, 6
    li $25, 0x7F800000
    and $21, $20, $25
    bne $21, $25, fail_add5 # result must be NaN
    nop
    FCSR_EXPECT FCSR_CAUSE_V | FCSR_FLAG_V, fail_add5
    FCSR_SET FCSR_RM_RN
    LDI 2, 0x7FC00001
    LDI 4, 0x3F800000
    add.s $f6, $f2, $f4
    MFC1 20, 6
    li $25, 0x7F800000
    and $21, $20, $25
    bne $21, $25, fail_add6
    nop
    FCSR_EXPECT FCSR_CAUSE_V | FCSR_FLAG_V, fail_add6
    fpu_reset_fcsr
    LDI 2, 0x7FC00001
    LDI 4, 0x3F800000
    LDI 30, 0x11223344
    li $16, 0x11223344
    FCSR_SET FCSR_EN_V | FCSR_RM_RN
    EXC_EXPECT 15
    add.s $f30, $f2, $f4
    EXC_UNEXPECTED
    MFC1 20, 30
    bne $20, $16, fail_add6
    nop
    FCSR_CAUSE_EXPECT 0x10
    nop
    fpu_reset_fcsr
    LDI 2, 0x7F800001
    LDI 4, 0x3F800000
    LDI 30, 0x11223344
    li $16, 0x11223344
    EXC_EXPECT 15
    add.s $f30, $f2, $f4
    EXC_UNEXPECTED
    MFC1 20, 30
    bne $20, $16, fail_add6
    nop
    FCSR_CAUSE_EXPECT 0x20
    nop
    fpu_reset_fcsr
    LDI 2, 0x00000001
    LDI 4, 0x3F800000
    LDI 30, 0x11223344
    li $16, 0x11223344
    EXC_EXPECT 15
    add.s $f30, $f2, $f4
    EXC_UNEXPECTED
    FCSR_CAUSE_EXPECT 0x20
    nop
    fpu_reset_fcsr
    FCSR_SET FCSR_RM_RN
    LDD 2, d_1_0
    LDD 4, d_1_0
    add.d $f6, $f2, $f4 # 2.0
    CHECK_DRESULT 6, d_2_0_o, fail_add7
    FCSR_EXPECT 0, fail_add7
    LDD 2, d_1_5
    LDD 4, d_2_25
    add.d $f6, $f2, $f4 # 3.75
    CHECK_DRESULT 6, d_3_75, fail_add7
    FCSR_EXPECT 0, fail_add7
    FCSR_SET FCSR_RM_RN
    LDD 2, d_1_0
    LDD 4, d_m1_0
    add.d $f6, $f2, $f4
    CHECK_DRESULT 6, d_pos0, fail_add7
    FCSR_EXPECT 0, fail_add7
    FCSR_SET FCSR_RM_RM
    LDD 2, d_1_0
    LDD 4, d_m1_0
    add.d $f6, $f2, $f4
    CHECK_DRESULT 6, d_neg0, fail_add7
    FCSR_EXPECT FCSR_RM_RM, fail_add7
    FCSR_SET FCSR_RM_RN
    LDD 2, d_maxnorm
    LDD 4, d_maxnorm
    add.d $f6, $f2, $f4
    CHECK_DRESULT 6, d_ovfinf, fail_add7
    FCSR_EXPECT FCSR_CAUSE_O | FCSR_CAUSE_I | FCSR_FLAG_O | FCSR_FLAG_I, fail_add7
    FCSR_SET FCSR_RM_RN
    LDD 2, d_inf
    LDD 4, d_neginf
    add.d $f6, $f2, $f4
    DMFC1 $24, $f6
    li $25, 0x7FF00000
    dsll $25, $25, 32
    and $21, $24, $25
    bne $21, $25, fail_add7 # NaN exponent all-ones
    nop
    FCSR_EXPECT FCSR_CAUSE_V | FCSR_FLAG_V, fail_add7
    fpu_reset_fcsr
    FCSR_SET FCSR_RM_RN
    LDD 2, d_snan
    LDD 4, d_1_0
    add.d $f6, $f2, $f4
    DMFC1 $24, $f6
    li $25, 0x7FF00000
    dsll $25, $25, 32
    and $21, $24, $25
    bne $21, $25, fail_add7
    nop
    FCSR_EXPECT FCSR_CAUSE_V | FCSR_FLAG_V, fail_add7
    fpu_reset_fcsr
    LDD 2, d_qnan
    LDD 4, d_1_0
    LDI 30, 0x11223344
    li $16, 0x11223344
    EXC_EXPECT 15
    add.d $f30, $f2, $f4
    EXC_UNEXPECTED
    MFC1 20, 30
    bne $20, $16, fail_add7
    nop
    FCSR_CAUSE_EXPECT 0x20
    nop
    fpu_reset_fcsr
    LDD 2, d_minsub
    LDD 4, d_1_0
    LDI 30, 0x11223344
    li $16, 0x11223344
    EXC_EXPECT 15
    add.d $f30, $f2, $f4
    EXC_UNEXPECTED
    FCSR_CAUSE_EXPECT 0x20
    nop
    fpu_reset_fcsr
    FCSR_SET FCSR_RM_RP
    LDI 2, 0xBF800000
    LDI 4, 0x3F800000
    add.s $f6, $f2, $f4
    CHECK_SRESULT 6, 0x00000000, fa_fail_cancel
    FCSR_EXPECT FCSR_RM_RP, fa_fail_cancel
    j PASS
    nop
fail_add1: j FAIL; nop
fail_add2: j FAIL; nop
fail_add3: j FAIL; nop
fail_add4: j FAIL; nop
fail_add5: j FAIL; nop
fail_add6: j FAIL; nop
fail_add7: j FAIL; nop
fa_fail_cancel: j FAIL
    nop
.end TEST_START
