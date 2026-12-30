# Rick-III arch test case: ifetch_tlbl_dslot_defer-cache-tlb-el-mm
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
    la $11, blob_words
    li $13, 0xA0100FF8
    li $12, 2
copy_loop1:
    lw $14, 0($11)
    nop
    sw $14, 0($13)
    addiu $11, $11, 4
    addiu $13, $13, 4
    addiu $12, $12, -1
    bne $12, $0, copy_loop1
    nop
    li $13, 0xBFC08000
    li $12, 20
copy_loop2:
    lw $14, 0($11)
    nop
    sw $14, 0($13)
    addiu $11, $11, 4
    addiu $13, $13, 4
    addiu $12, $12, -1
    bne $12, $0, copy_loop2
    nop
    li $8, 1
    mtc0 $8, $0
    li $8, 0x55688000
    mtc0 $8, $10
    li $8, 0x1
    mtc0 $8, $2
    li $8, 0x401F
    mtc0 $8, $3
    tlbwi
    nop
    li $8, 3
    mtc0 $8, $0
    li $8, 0x5568c000
    mtc0 $8, $10
    li $8, 0x409F
    mtc0 $8, $2
    li $8, 0x1
    mtc0 $8, $3
    tlbwi
    nop
    li $10, 0xA0102000
    li $9, 0x1234
    sw $9, 0x12c($10)
    sw $0, 0x1c($10)
    EXC_EXPECT_HANDLER 9, ash_break_handler, 2
    li $18, 0x5568a7E0
    li $17, 0x5568c000
    li $3, 0xDEADBEEF
    li $29, 0x5568c100
    li $2, 0
    li $8, 0x10400010
    mtc0 $8, $12
    nop
    nop
    nop
    nop
    nop
    li $8, 0x55689FF8
    jr $8
    nop
1: j 1b
    nop
.end TEST_START
.balign 32
.ent ash_break_handler
ash_break_handler:
    lui $26, 0xBFC0
    addiu $26, $26, 0x7020
    sw $0, 16($26)
    beqz $2, h_fail
    nop
    li $26, 0xB0000000
    li $27, 1
    sw $27, 0($26)
2: j 2b
    nop
h_fail:
    li $26, 0xB0000000
    sw $0, 0($26)
3: j 3b
    nop
.end ash_break_handler
    .section .rodata, "a", @progbits
    .align 4
blob_words:
    .word 0x8E43183C
    .word 0x10600007
    .word 0x8FBF002C
    .word 0x24020000
    .word 0x0000000D
    .word 0x1000FFFF
    .word 0x00000000
    .word 0x00000000
    .word 0x00000000
    .word 0x24081234
    .word 0x17E80007
    .word 0x00000000
    .word 0x14600005
    .word 0x00000000
    .word 0x24020001
    .word 0x0000000D
    .word 0x1000FFFF
    .word 0x00000000
    .word 0x24020000
    .word 0x0000000D
    .word 0x1000FFFF
    .word 0x00000000
