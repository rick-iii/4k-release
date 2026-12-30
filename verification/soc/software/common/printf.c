// printf.c — minimal printf for the Rick-III SoC (outputs via the UART).

#include <stdarg.h>
#include "printf.h"
#include "uart.h"

// -----------------------------------------------------------------------
// Internal helpers (varargs are read as unsigned int / long)
// -----------------------------------------------------------------------
static void print_char(char c)     { uart_putchar(c); }

static void print_str(const char *s)
{
    while (*s)
        uart_putchar(*s++);
}

static void print_unsigned(unsigned long v, int base, int upper)
{
    char buf[24];
    int  i = 0;
    const char *digits = upper ? "0123456789ABCDEF" : "0123456789abcdef";

    if (v == 0) {
        uart_putchar('0');
        return;
    }
    while (v) {
        buf[i++] = digits[v % base];
        v /= base;
    }
    while (i > 0)
        uart_putchar(buf[--i]);
}

// Zero-padded unsigned, e.g. "%04x" -> at least 4 hex digits.  CoreMark
// prints list/matrix/state CRCs as %04x; without the padding the "4" runs
// would concatenate into an ambiguous string.
static void print_unsigned_width(unsigned long v, int base, int upper, int width)
{
    char buf[24];
    int  i = 0;
    const char *digits = upper ? "0123456789ABCDEF" : "0123456789abcdef";
    unsigned long tmp = v;

    if (v == 0) tmp = 1;               // "0" is one digit
    while (tmp) { buf[i++] = digits[tmp % base]; tmp /= base; }
    if (v == 0) { buf[0] = '0'; i = 1; }
    while (i < width) { buf[i++] = '0'; }   // pad to the requested width
    while (i > 0)
        uart_putchar(buf[--i]);
}

static void print_int(long v)
{
    if (v < 0) {
        uart_putchar('-');
        print_unsigned((unsigned long)(-v), 10, 0);
    } else {
        print_unsigned((unsigned long)v, 10, 0);
    }
}

// -----------------------------------------------------------------------
// vprintf — the formatting core (printf wraps it).  %c %s %d %u %x %X %p %%
// plus %l (long prefix: covers coremark's %lu/%ld) and a %0<width> zero-pad
// (covers coremark's %04x CRC prints).
// -----------------------------------------------------------------------
int vprintf(const char *fmt, va_list ap)
{
    while (*fmt) {
        int width = 0;

        if (*fmt != '%') {
            uart_putchar(*fmt++);
            continue;
        }
        fmt++;                       // skip '%'

        // Optional zero-padded width: "%0<width>", e.g. "%04x".
        if (*fmt == '0') {
            fmt++;
            while (*fmt >= '0' && *fmt <= '9')
                width = width * 10 + (*fmt++ - '0');
        }

        // Optional long flag: "%l", e.g. "%lu" / "%ld" / "%lx".
        int is_long = 0;
        if (*fmt == 'l') {
            is_long = 1;
            fmt++;
        }

        switch (*fmt) {
        case 'c':
            print_char((char)va_arg(ap, int));
            break;
        case 's': {
            const char *s = va_arg(ap, const char *);
            if (!s) s = "(null)";
            print_str(s);
            break;
        }
        case 'd':
            print_int(is_long ? va_arg(ap, long) : (long)va_arg(ap, int));
            break;
        case 'u':
            print_unsigned(is_long ? (unsigned long)va_arg(ap, long)
                                   : (unsigned long)va_arg(ap, unsigned int),
                           10, 0);
            break;
        case 'x':
            print_unsigned_width(is_long ? (unsigned long)va_arg(ap, long)
                                         : (unsigned long)va_arg(ap, unsigned int),
                                 16, 0, width ? width : 1);
            break;
        case 'X':
            print_unsigned(is_long ? (unsigned long)va_arg(ap, long)
                                   : (unsigned long)va_arg(ap, unsigned int),
                           16, 1);
            break;
        case 'p':
            print_str("0x");
            print_unsigned((unsigned long)va_arg(ap, void *), 16, 0);
            break;
        case '%':
            uart_putchar('%');
            break;
        default:
            uart_putchar('%');
            uart_putchar(*fmt);
            break;
        }
        fmt++;
    }
    return 0;
}

int printf(const char *fmt, ...)
{
    va_list ap;
    va_start(ap, fmt);
    vprintf(fmt, ap);
    va_end(ap);
    return 0;
}
