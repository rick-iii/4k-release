.equ DCACHE_NLINES, 128
.equ DCACHE_LINESZ, 64
.equ DCACHE_BASE, 0xBFC08000
.text
.globl cache_init
.ent cache_init
cache_init:
    move $t8, $ra
    li $t0, DCACHE_NLINES
    li $t1, DCACHE_BASE
1: ld $t2, 0($t1)
    addiu $t1, $t1, DCACHE_LINESZ
    addiu $t0, $t0, -1
    bne $t0, $zero, 1b
    nop
    move $ra, $t8
    jr $ra
    nop
.end cache_init
