// uart.c — UART 16550 polling driver for the Rick-III SoC.

#include "uart.h"

// Register access: BYTE loads/stores to the word-spaced registers.
//
// The 16550 registers are byte-wide; the AHB wrapper only spaces them 4 bytes
// apart.  A 32-bit store puts the value in the lowest-addressed byte only for
// little-endian (the core's BE byte lanes are reversed), so word accesses
// silently wrote 0 to every register under +ENDIAN=1 -- the LE-only look of
// this driver was a portability bug, not a hardware issue.  Byte accesses are
// endian-agnostic: the byte always rides the lane selected by its address.
#define UART_RD(off)    (*(volatile unsigned char *)(UART_BASE + (off)))
#define UART_WR(off, v) (*(volatile unsigned char *)(UART_BASE + (off)) = \
                         (unsigned char)(v))

// uart_init — program the baud-rate divisor and 8N1.
//   baud_divisor = clk_hz / (16 * baud)   (clk = 50 MHz -> 27 @ 115200)
void uart_init(unsigned int baud_divisor)
{
    UART_WR(UART_LCR, UART_LCR_DLAB);            // divisor latch access
    UART_WR(UART_THR, baud_divisor & 0xFF);      // divisor low
    UART_WR(UART_IER, (baud_divisor >> 8) & 0xFF); // divisor high
    UART_WR(UART_LCR, UART_LCR_8N1);             // 8N1, clear DLAB
    UART_WR(UART_FCR, 0x01);                     // enable TX FIFO
}

void uart_putchar(char c)
{
    // Wait for the transmit holding register to be empty
    while (!(UART_RD(UART_LSR) & UART_LSR_THRE))
        ;
    UART_WR(UART_THR, c);
}

char uart_getchar(void)
{
    while (!(UART_RD(UART_LSR) & UART_LSR_DR))
        ;
    return (char)UART_RD(UART_RBR);
}

int uart_puts(const char *s)
{
    while (*s)
        uart_putchar(*s++);
    return 0;
}

// uart_flush — wait until the transmitter is fully drained (THR empty AND
// shift register empty).  Needed before a test signals PASS via the magic
// address: the testbench finishes on the magic write, so any characters
// still in the UART would never be transmitted/displayed.
void uart_flush(void)
{
    while (!(UART_RD(UART_LSR) & UART_LSR_TEMT))
        ;
}
