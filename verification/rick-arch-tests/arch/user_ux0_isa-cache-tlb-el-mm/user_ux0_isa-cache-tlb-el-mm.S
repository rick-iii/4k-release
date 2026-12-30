# Rick-III arch test case: user_ux0_isa-cache-tlb-el-mm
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
    li $sp, 0xBFC0F000
    lui $8, 0xBFC0
    addiu $8, $8, 0x7050
    sw $zero, 0($8)
    nop
    EXC_EXPECT_HANDLER 10, ux0_ri_handler, 2
    dli $16, 0x1111111111111111
    dli $17, 0x2222222222222222
    dli $18, 0x3333333333333333
    li $1, 0x13572468
    li $2, 0x24681357
    mthi $1
    mtlo $2
    nop
    li $8, 0x10400010
    mtc0 $8, $12
    nop
    nop
    nop
    nop
    nop
    lui $19, 0x8000
    addiu $20, $zero, -1
    sll $21, $20, 1
    srl $22, $19, 31
    sra $23, $19, 31
    addiu $24, $zero, 0x8000
    addu $25, $24, $24
    .word 0x0232802C
    .word 0x0232802D
    .word 0x0232802E
    .word 0x0232802F
    .word 0x02328014
    .word 0x02328016
    .word 0x02328017
    .word 0x00118078
    .word 0x0011807A
    .word 0x0011807B
    .word 0x0011807C
    .word 0x0011807E
    .word 0x0011807F
    .word 0x0232001C
    .word 0x0232001D
    .word 0x0232001E
    .word 0x0232001F
    .word 0x62300001
    .word 0x66300001
    .word 0xDC100000
    .word 0x68100000
    .word 0x6C100000
    .word 0x9C100000
    .word 0xD0100000
    .word 0xFC100000
    .word 0xB0100000
    .word 0xB4100000
    .word 0xF0100000
    .word 0x40306000
    .word 0x40B00000
    lui $8, 0xBFC0
    addiu $8, $8, 0x7030
    sw $zero, 0($8)
    nop
    lui $8, 0xBFC0
    addiu $8, $8, 0x7050
    lw $9, 0($8)
    nop
    li $10, 30
    bne $9, $10, fail
    nop
    dli $9, 0x1111111111111111
    bne $16, $9, fail
    nop
    dli $9, 0x2222222222222222
    bne $17, $9, fail
    nop
    dli $9, 0x3333333333333333
    bne $18, $9, fail
    nop
    mfhi $9
    li $10, 0x13572468
    bne $9, $10, fail
    nop
    mflo $9
    li $10, 0x24681357
    bne $9, $10, fail
    nop
    li $9, -2147483648
    bne $19, $9, fail
    nop
    li $9, -1
    bne $20, $9, fail
    nop
    li $9, -2
    bne $21, $9, fail
    nop
    li $9, 1
    bne $22, $9, fail
    nop
    li $9, -1
    bne $23, $9, fail
    nop
    li $9, -65536
    bne $25, $9, fail
    nop
    mfc0 $9, $12
    nop
    andi $9, $9, 0x38
    bnez $9, fail
    nop
    j PASS
    nop
fail:
    j FAIL
    nop
.end TEST_START
.balign 32
.ent ux0_ri_handler
ux0_ri_handler:
    lui $k0, 0xBFC0
    addiu $k0, $k0, 0x7050
    lw $k1, 0($k0)
    addiu $k1, $k1, 1
    sw $k1, 0($k0)
    nop
    dmfc0 $k0, $14
    nop
    daddiu $k0, $k0, 4
    mtc0 $k0, $14
    nop
    lui $k0, 0xBFC0
    addiu $k0, $k0, 0x7050
    lw $k1, 0($k0)
    nop
    li $k0, 30
    bne $k1, $k0, 1f
    nop
    mfc0 $k0, $12
    nop
    li $k1, -25
    and $k0, $k0, $k1
    mtc0 $k0, $12
    nop
1:
    lui $k0, 0xBFC0
    addiu $k0, $k0, 0x7020
    li $k1, 2
    sw $k1, 16($k0)
    nop
    eret
    nop
.end ux0_ri_handler
