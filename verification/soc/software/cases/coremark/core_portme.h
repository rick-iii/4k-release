/*
 * core_portme.h — Rick-III SoC (MIPS III) CoreMark port.
 *
 * Based on the EEMBC barebones port (Apache-2.0), adapted for the
 * Rick-III bare-metal MIPS III SoC environment: no OS, no libc, no FPU.
 * The core benchmark sources live in the coremark submodule root; this
 * header + core_portme.c + ee_printf.c provide the port layer.
 */
#ifndef CORE_PORTME_H
#define CORE_PORTME_H

/************************/
/* Data types and settings */
/************************/
/* No FPU on Rick-III (msoft-float): all float config off. */
#ifndef HAS_FLOAT
#define HAS_FLOAT 0
#endif
/* No time.h in the freestanding environment. */
#ifndef HAS_TIME_H
#define HAS_TIME_H 0
#endif
#ifndef USE_CLOCK
#define USE_CLOCK 0
#endif
/* No stdio.h; ee_printf is provided by the port. */
#ifndef HAS_STDIO
#define HAS_STDIO 0
#endif
#ifndef HAS_PRINTF
#define HAS_PRINTF 0
#endif

/* Definitions : COMPILER_VERSION, COMPILER_FLAGS, MEM_LOCATION */
#ifndef COMPILER_VERSION
#define COMPILER_VERSION "GCC"
#endif
#ifndef COMPILER_FLAGS
#define COMPILER_FLAGS "mips3 -mabi=64 -O2"
#endif
#ifndef MEM_LOCATION
#define MEM_LOCATION "STATIC"
#endif

/* Data Types : MIPS III, 64-bit regs, but CoreMark uses 32-bit data. */
typedef signed short   ee_s16;
typedef unsigned short ee_u16;
typedef signed int     ee_s32;
typedef unsigned char  ee_u8;
typedef unsigned int   ee_u32;
typedef unsigned long long ee_u64;   /* for CORETIMETYPE (CP0 Count is 64-bit) */
/* No float: map ee_f32 to a 4-byte type so struct sizes match the
   original benchmark layout. */
typedef unsigned int   ee_f32;
/* MIPS III mabi=64: pointers are 8 bytes, so ee_ptr_int (the CoreMark
   pointer-holding integer) and ee_size_t MUST be 8 bytes too — a 4-byte
   type truncates list pointers and the port/core_util sanity checks fire. */
typedef unsigned long  ee_ptr_int;
typedef unsigned long  ee_size_t;
#define NULL ((void *)0)
#define align_mem(x) (void *)(4 + (((ee_ptr_int)(x)-1) & ~3))

/* Configuration : CORE_TICKS
        CP0 Count register (reg 9) increments every cycle at 50 MHz.
 */
#define CORETIMETYPE ee_u64
typedef ee_u64 CORE_TICKS;

/* Configuration : SEED_METHOD */
#ifndef SEED_METHOD
#define SEED_METHOD SEED_VOLATILE
#endif

/* Configuration : MEM_METHOD — static buffers (no malloc on bare metal). */
#ifndef MEM_METHOD
#define MEM_METHOD MEM_STATIC
#endif

/* Configuration : MULTITHREAD — single context. */
#ifndef MULTITHREAD
#define MULTITHREAD 1
#define USE_PTHREAD 0
#define USE_FORK    0
#define USE_SOCKET  0
#endif

/* main() has no argc/argv support in the boot environment. */
#ifndef MAIN_HAS_NOARGC
#define MAIN_HAS_NOARGC 1
#endif
#ifndef MAIN_HAS_NORETURN
#define MAIN_HAS_NORETURN 1
#endif

/* Variable : default_num_contexts */
extern ee_u32 default_num_contexts;

typedef struct CORE_PORTABLE_S
{
    ee_u8 portable_id;
} core_portable;

/* target specific init/fini */
void portable_init(core_portable *p, int *argc, char *argv[]);
void portable_fini(core_portable *p);

#if !defined(PROFILE_RUN) && !defined(PERFORMANCE_RUN) \
    && !defined(VALIDATION_RUN)
#if (TOTAL_DATA_SIZE == 1200)
#define PROFILE_RUN 1
#elif (TOTAL_DATA_SIZE == 2000)
#define PERFORMANCE_RUN 1
#else
#define VALIDATION_RUN 1
#endif
#endif

int ee_printf(const char *fmt, ...);

#endif /* CORE_PORTME_H */
