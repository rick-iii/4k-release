// uart.h — UART 16550 driver (polling) for the Rick-III SoC.
//
// The UART sits at PA 0x1FD00000 (kseg1 VA 0xBFD00000, uncached).  The
// AHB wrapper registers are word-spaced: THR/RBR at +0, IER +4, FCR/IIR
// +8, LCR +0xC, MCR +0x10, LSR +0x14, MSR +0x18, SCR +0x1C.

#ifndef UART_H
#define UART_H

#define UART_BASE  0xBFD00000UL          // kseg1 -> PA 0x1FD00000

#define UART_THR   0x00                  // transmit holding register
#define UART_RBR   0x00                  // receive buffer register
#define UART_IER   0x04                  // interrupt enable
#define UART_FCR   0x08                  // FIFO control
#define UART_LCR   0x0C                  // line control
#define UART_MCR   0x10                  // modem control
#define UART_LSR   0x14                  // line status

#define UART_LSR_THRE 0x20               // transmit holding register empty
#define UART_LSR_TEMT 0x40               // transmitter empty (THR + shift reg)
#define UART_LSR_DR   0x01               // data ready

// 8N1: 8 data bits, no parity, 1 stop bit; clear DLAB (bit 7)
#define UART_LCR_8N1 0x03
#define UART_LCR_DLAB 0x80

void uart_init(unsigned int baud_divisor);
void uart_putchar(char c);
char uart_getchar(void);
int  uart_puts(const char *s);
void uart_flush(void);

#endif
