// hello.c — SoC smoke test with UART console output.
//
// Initializes the UART (115200 8N1), prints via the common printf, then
// signals PASS through the testbench magic address (kseg1 VA 0xB0000000
// -> PA 0x1000_0000).

#include "uart.h"
#include "printf.h"

void main(void)
{
    // 50 MHz SoC clock / (16 * 115200) ≈ 27
    uart_init(27);

    printf("Hello, Rick-III SoC!\n");
    printf("UART console + printf: %d %u %x %X %s %c\n",
           -42, 3000000000u, 0xdeadbeef, 0xABC, "ok", '!');
    printf("boot: %p\n", (void *)0xBFC00000UL);

    uart_flush();                // drain TX before PASS (TB finishes on magic write)

    volatile unsigned long *magic = (volatile unsigned long *)0xB0000000UL;
    *magic = 1UL;                // PASS
    for (;;) ;
}
