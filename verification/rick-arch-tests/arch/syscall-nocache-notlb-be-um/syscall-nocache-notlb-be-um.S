# Rick-III arch test case: syscall-nocache-notlb-be-um
# Configuration: caches off, TLB off, endian BE, mode user, FPU no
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
    lui $s7, 0x0040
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
    lui $s7, 0x0040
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
    lui $s7, 0x0040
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
    lui $s7, 0x0040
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
    lui $s7, 0x0040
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
# syscall.S — SYSCALL exception with strict cause + EPC verification.
# Each SYSCALL must raise ExcCode 8 (Sys) with EPC pointing at the
# syscall instruction itself; the handler skips it (EPC+4).
.text
.globl TEST_START
.ent TEST_START
define_common_labels
.set mips3
.set noreorder
TEST_START:
    # Test 1: SYSCALL (code 0) -> EX_SYS, EPC = syscall instr
    EXC_EXPECT 8
    syscall
    EXC_UNEXPECTED
    # Test 2: SYSCALL (code 1) — different syscall code field
    EXC_EXPECT 8
    syscall 1
    EXC_UNEXPECTED
    # Test 3: SYSCALL (code 0x55555) — large code field
    EXC_EXPECT 8
    syscall 0x55555
    EXC_UNEXPECTED
    # Test 4: SYSCALL (code 0xAAAAA)
    EXC_EXPECT 8
    syscall 0xAAAAA
    EXC_UNEXPECTED
    # Test 5: SYSCALL (code 0xFFFFF)
    EXC_EXPECT 8
    syscall 0xFFFFF
    EXC_UNEXPECTED
    EXC_EXPECT_HANDLER 8, syscall_code_handler, 2
    .word 0x02AAAA8C
    EXC_UNEXPECTED
    li $s3, 0x00407000 + 0x100
    lw $s4, 0($s3)
    li $v1, 0x02AAAA8C
    bne $s4, $v1, fail_code
    nop
    j PASS
    nop
.end TEST_START
fail_code:
    j FAIL
    nop
.balign 32
.ent syscall_code_handler
syscall_code_handler:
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
.end syscall_code_handler
