# Rick-III arch test case: trap+32-cache-tlb-el-mm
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
# trap.S — Trap instructions: no-trap cases (condition false) AND
# trap-taking cases (condition true → EX_Tr, ExcCode 13, strict EPC).
.text
.globl TEST_START
.ent TEST_START
define_common_labels
.set mips3
.set noreorder
TEST_START:
    # --- No-trap cases (conditions false) ---
    li $t0, 5
    li $t1, 10
    tge $t0, $t1 # 5 >= 10? No
    tgeu $t0, $t1
    tlt $t1, $t0 # 10 < 5? No
    tltu $t1, $t0
    teq $t0, $t1 # 5 == 10? No
    tne $t0, $t0 # 5 != 5? No
    tgei $t0, 10
    tgeiu $t0, 10
    tlti $t1, 5
    tltiu $t1, 5
    teqi $t0, 10
    tnei $t0, 5
    # --- Trap-taking cases: EX_Tr (13), strict EPC ---
    # TGE taken: 10 >= 5
    li $t0, 10
    li $t1, 5
    EXC_EXPECT 13
    tge $t0, $t1
    EXC_UNEXPECTED
    # TGEU taken: 5 >= 5 (unsigned equal)
    li $t0, 5
    li $t1, 5
    EXC_EXPECT 13
    tgeu $t0, $t1
    EXC_UNEXPECTED
    # TLT taken: 3 < 5
    li $t0, 3
    li $t1, 5
    EXC_EXPECT 13
    tlt $t0, $t1
    EXC_UNEXPECTED
    # TLTU taken
    li $t0, 3
    li $t1, 5
    EXC_EXPECT 13
    tltu $t0, $t1
    EXC_UNEXPECTED
    # TEQ taken: 7 == 7
    li $t0, 7
    li $t1, 7
    EXC_EXPECT 13
    teq $t0, $t1
    EXC_UNEXPECTED
    # TNE taken: 4 != 5
    li $t0, 4
    li $t1, 5
    EXC_EXPECT 13
    tne $t0, $t1
    EXC_UNEXPECTED
    # --- Immediate traps taken (TGEI/TGEIU/TLTI/TLTIU/TEQI/TNEI) ---
    li $t0, 5
    EXC_EXPECT 13
    tgei $t0, 5
    EXC_UNEXPECTED
    li $t0, 5
    EXC_EXPECT 13
    tgeiu $t0, 5
    EXC_UNEXPECTED
    li $t0, 3
    EXC_EXPECT 13
    tlti $t0, 5
    EXC_UNEXPECTED
    li $t0, 3
    EXC_EXPECT 13
    tltiu $t0, 5
    EXC_UNEXPECTED
    li $t0, 7
    EXC_EXPECT 13
    teqi $t0, 7
    EXC_UNEXPECTED
    li $t0, 4
    EXC_EXPECT 13
    tnei $t0, 5
    EXC_UNEXPECTED
.macro LI64 reg, hi, lo
    lui $at, ((\hi >> 16) & 0xFFFF)
    ori $at, $at, (\hi & 0xFFFF)
    dsll32 $at, $at, 0
    lui \reg, ((\lo >> 16) & 0xFFFF)
    ori \reg, \reg, (\lo & 0xFFFF)
    dsll32 \reg, \reg, 0
    dsrl32 \reg, \reg, 0
    or \reg, \reg, $at
.endm
.macro TRAP_R op
    EXC_EXPECT 13
    \op $s1, $s2
    EXC_UNEXPECTED
.endm
.macro TRAP_I op, imm
    EXC_EXPECT 13
    \op $s1, \imm
    EXC_UNEXPECTED
.endm
    li $s1, -1
    li $s2, 0
    tge $s1, $s2
    tltu $s1, $s2
    teq $s1, $s2
    TRAP_R tgeu
    TRAP_R tlt
    TRAP_R tne
    li $s1, 0
    li $s2, -1
    tgeu $s1, $s2
    tlt $s1, $s2
    teq $s1, $s2
    TRAP_R tge
    TRAP_R tltu
    TRAP_R tne
    LI64 $s1, 0xFFFFFFFF, 0x00000000
    li $s2, 1
    tltu $s1, $s2
    teq $s1, $s2
    TRAP_R tgeu
    TRAP_R tlt
    TRAP_R tne
    LI64 $s1, 0x00000000, 0xFFFFFFFF
    LI64 $s2, 0xFFFFFFFF, 0xFFFFFFFF
    tgeu $s1, $s2
    tlt $s1, $s2
    teq $s1, $s2
    TRAP_R tge
    TRAP_R tltu
    TRAP_R tne
    li $s1, 0
    tlti $s1, 0
    tnei $s1, 0
    li $s1, -1
    tgei $s1, 0
    tltiu $s1, 0
    TRAP_I tlti, 0
    TRAP_I tgeiu, 0
    TRAP_I tgeiu, -1
    tltiu $s1, -1
    li $s1, 1
    tgeiu $s1, -1
    TRAP_I tltiu, -1
    li $s1, 0x8000
    teqi $s1, -32768
    TRAP_I tnei, -32768
    li $s1, -32768
    tnei $s1, -32768
    TRAP_I teqi, -32768
    li $s1, 0x10000
    tgeiu $s1, -32768
    TRAP_I tltiu, -32768
    li $s1, 0
    TRAP_I tgei, 0
    TRAP_I teqi, 0
    TRAP_I tlti, 1
    TRAP_I tnei, 1
    li $s1, -1
    li $s2, 0
    TRAP_R tgeu
    li $v1, -1
    bne $s1, $v1, fail
    nop
    bne $s2, $zero, fail
    nop
    EXC_EXPECT_HANDLER 13, trap_code_handler, 2
    .word 0x0000A970
    EXC_UNEXPECTED
    li $s3, 0xBFC07000 + 0x100
    lw $s4, 0($s3)
    li $v1, 0x0000A970
    bne $s4, $v1, fail
    nop
    EXC_EXPECT_HANDLER 13, trap_code_handler, 2
    .word 0x00005574
    EXC_UNEXPECTED
    lw $s4, 0($s3)
    li $v1, 0x00005574
    bne $s4, $v1, fail
    nop
    li $1, 1
    EXC_EXPECT_HANDLER 13, trap_code_handler, 2
    .word 0x0001FFF6
    EXC_UNEXPECTED
    lw $s4, 0($s3)
    li $v1, 0x0001FFF6
    bne $s4, $v1, fail
    nop
    EXC_EXPECT 13
1: beq $zero, $zero, 2f
    tgei $zero, 0
2:
    j PASS
    nop
fail:
    j FAIL
    nop
.end TEST_START
.balign 32
.ent trap_code_handler
trap_code_handler:
    lui $k0, 0xBFC0
    addiu $k0, $k0, 0x7100
    dmfc0 $k1, $14
    nop
    lw $k1, 0($k1)
    sw $k1, 0($k0)
    dmfc0 $k1, $14
    nop
    addiu $k1, $k1, 4
    mtc0 $k1, $14
    nop
    lui $k0, 0xBFC0
    addiu $k0, $k0, 0x7030
    sw $zero, 0($k0)
    j exc_return
    nop
.end trap_code_handler
