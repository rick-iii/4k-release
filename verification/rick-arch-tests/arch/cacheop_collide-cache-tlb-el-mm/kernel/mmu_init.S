.text
.globl tlb_flush_all
.ent tlb_flush_all
.set noreorder
.set nomacro
.set mips3
tlb_flush_all:
    li $t3, 48
    li $t2, 0x80000000
    li $t1, 0
    mtc0 $zero, $2
    mtc0 $zero, $3
1:
    mtc0 $t1, $0
    sll $t0, $t1, 13
    or $t0, $t2, $t0
    mtc0 $t0, $10
    tlbwi
    daddiu $t3, $t3, -1
    bnez $t3, 1b
    daddiu $t1, $t1, 1
    jr $ra
    nop
.end tlb_flush_all
.set reorder
.set macro
.text
.globl mmu_init
.ent mmu_init
.set noreorder
.set nomacro
.set mips3
mmu_init:
    move $t8, $ra
    mtc0 $zero, $0
    li $t0, 0x10001
    mtc0 $t0, $10
    lui $t0, 0x7F
    ori $t0, $t0, 0x21E
    mtc0 $t0, $2
    lui $t0, 0x7F
    ori $t0, $t0, 0x25E
    mtc0 $t0, $3
    tlbwi
    li $t0, 0x1
    mtc0 $t0, $10
    move $ra, $t8
    jr $ra
    nop
.set reorder
.set macro
.end mmu_init
.text
.globl mmu_user_init
.ent mmu_user_init
.set noreorder
.set nomacro
.set mips3
mmu_user_init:
    move $t8, $ra
    li $t1, 8
    li $t2, 0x200
    li $4, 0
    li $5, 1
1:
    mtc0 $5, $0
    sll $t0, $t2, 13
    ori $t0, $t0, 0x0001
    mtc0 $t0, $10
    li $t3, 0x7F0000
    sll $t0, $4, 6
    or $t3, $t3, $t0
    ori $t3, $t3, 0x0016
    mtc0 $t3, $2
    addiu $t0, $4, 1
    sll $t0, $t0, 6
    li $t3, 0x7F0000
    or $t3, $t3, $t0
    ori $t3, $t3, 0x0016
    mtc0 $t3, $3
    tlbwi
    addiu $5, $5, 1
    addiu $t2, $t2, 1
    addiu $4, $4, 2
    sltiu $t0, $5, 9
    bnez $t0, 1b
    nop
    mtc0 $5, $0
    li $t0, 0x0000600001
    mtc0 $t0, $10
    li $t0, 0x00400016
    mtc0 $t0, $2
    li $t0, 0x00400216
    mtc0 $t0, $3
    tlbwi
    li $5, 12
    mtc0 $5, $0
    dli $t0, 0x00000001A0000001
    mtc0 $t0, $10
    li $t0, 0x00007C056
    mtc0 $t0, $2
    li $t0, 0x00007C096
    mtc0 $t0, $3
    tlbwi
    li $t0, 0x0A0B0C0D
    li $t1, 0xA1F02000
    sw $t0, 0($t1)
    li $t0, 0x11111111
    li $t1, 0xA0001000
    sw $t0, 0($t1)
    li $5, 13
    mtc0 $5, $0
    dli $t0, 0x00000001A1000001
    mtc0 $t0, $10
    li $t0, 0x00007C156
    mtc0 $t0, $2
    li $t0, 0x00007C196
    mtc0 $t0, $3
    tlbwi
    li $5, 14
    mtc0 $5, $0
    dli $t0, 0x00000001B1000001
    mtc0 $t0, $10
    li $t0, 0x00007C156
    mtc0 $t0, $2
    li $t0, 0x00007C196
    mtc0 $t0, $3
    tlbwi
    jal mmu_highxuseg_init
    nop
    jal mmu_user_code_init
    nop
    li $t0, 0x00000001
    mtc0 $t0, $10
    move $ra, $t8
    jr $ra
    nop
.set reorder
.set macro
.end mmu_user_init
.globl mmu_user_code_init
.ent mmu_user_code_init
mmu_user_code_init:
    move $t9, $ra
    li $5, 15
    mtc0 $5, $0
    dli $t0, 0x00000000BFC00001
    mtc0 $t0, $10
    li $t0, 0x007F0016
    mtc0 $t0, $2
    li $t0, 0x007F0056
    mtc0 $t0, $3
    tlbwi
    li $5, 40
    mtc0 $5, $0
    li $t0, -1
    dsll $t0, $t0, 32
    li $t1, 0xBFC00001
    or $t0, $t0, $t1
    mtc0 $t0, $10
    li $t0, 0x007F0016
    mtc0 $t0, $2
    li $t0, 0x007F0056
    mtc0 $t0, $3
    tlbwi
    jr $ra
    nop
.end mmu_user_code_init
.text
.globl mmu_highxuseg_init
.ent mmu_highxuseg_init
.set noreorder
.set nomacro
.set mips3
mmu_highxuseg_init:
    move $t9, $ra
    li $5, 10
    mtc0 $5, $0
    dli $t0, 0x00000000F0000001
    mtc0 $t0, $10
    li $t0, 0x0000000000000017
    mtc0 $t0, $2
    li $t0, 0x0000000000000057
    mtc0 $t0, $3
    tlbwi
    move $ra, $t9
    jr $ra
    nop
.end mmu_highxuseg_init
.set reorder
.set macro
