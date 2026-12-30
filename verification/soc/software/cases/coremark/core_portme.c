/*
 * core_portme.c — Rick-III SoC (MIPS III) CoreMark port.
 *
 * Based on the EEMBC barebones port (Apache-2.0).  Timing uses the CP0
 * Count register (reg 9), which increments every cycle at 50 MHz.  The
 * UART (kseg1 0xBFD00000) is initialized here; the magic-address PASS
 * write is done from main() after the run (portable_fini).
 */
#include "coremark.h"
#include "core_portme.h"
#include "uart.h"

#if VALIDATION_RUN
volatile ee_s32 seed1_volatile = 0x3415;
volatile ee_s32 seed2_volatile = 0x3415;
volatile ee_s32 seed3_volatile = 0x66;
#endif
#if PERFORMANCE_RUN
volatile ee_s32 seed1_volatile = 0x0;
volatile ee_s32 seed2_volatile = 0x0;
volatile ee_s32 seed3_volatile = 0x66;
#endif
#if PROFILE_RUN
volatile ee_s32 seed1_volatile = 0x8;
volatile ee_s32 seed2_volatile = 0x8;
volatile ee_s32 seed3_volatile = 0x8;
#endif
volatile ee_s32 seed4_volatile = ITERATIONS;
volatile ee_s32 seed5_volatile = 0;

/* Timing : CP0 Count register (reg 9), 50 MHz. */
static inline ee_u64 read_count(void)
{
    ee_u64 v;
    __asm__ __volatile__("mfc0 %0, $9" : "=r"(v));
    return v;
}

CORETIMETYPE
barebones_clock(void)
{
    return read_count();
}

#define GETMYTIME(_t)              (*_t = barebones_clock())
#define MYTIMEDIFF(fin, ini)       ((fin) - (ini))
#define TIMER_RES_DIVIDER          1
#define SAMPLE_TIME_IMPLEMENTATION 1
#define EE_TICKS_PER_SEC           (50000000ULL / TIMER_RES_DIVIDER)

static CORETIMETYPE start_time_val, stop_time_val;

void
start_time(void)
{
    GETMYTIME(&start_time_val);
}
void
stop_time(void)
{
    GETMYTIME(&stop_time_val);
}
CORE_TICKS
get_time(void)
{
    return (CORE_TICKS)(MYTIMEDIFF(stop_time_val, start_time_val));
}
secs_ret
time_in_secs(CORE_TICKS ticks)
{
    return ((secs_ret)ticks) / (secs_ret)EE_TICKS_PER_SEC;
}

ee_u32 default_num_contexts = 1;

/* portable_init : init the UART (115200 @ 50 MHz, divisor 27) and sanity
 * check the data-type assumptions the benchmark relies on. */
void
portable_init(core_portable *p, int *argc, char *argv[])
{
    (void)argc;
    (void)argv;

    uart_init(27);

    if (sizeof(ee_ptr_int) != sizeof(ee_u8 *))
        ee_printf("ERROR! Please define ee_ptr_int to a type that holds a "
                  "pointer!\n");
    if (sizeof(ee_u32) != 4)
        ee_printf("ERROR! Please define ee_u32 to a 32b unsigned type!\n");
    p->portable_id = 1;
}

void
portable_fini(core_portable *p)
{
    /* Drain the UART, then write PASS to the magic address (kseg1 VA
     * 0xB0000000 -> PA 0x1000_0000) so the testbench $finish-es. */
    uart_flush();
    volatile unsigned long *magic = (volatile unsigned long *)0xB0000000UL;
    *magic = 1UL;
    p->portable_id = 0;
}
