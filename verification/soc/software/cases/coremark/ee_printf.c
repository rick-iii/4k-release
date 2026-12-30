/*
 * ee_printf.c — Rick-III SoC CoreMark port.
 *
 * CoreMark calls ee_printf for output; delegate to the SoC's common
 * printf (which drives the UART via common/printf.c).
 */
#include <stdarg.h>
#include "printf.h"

int ee_printf(const char *fmt, ...)
{
    int r;
    va_list ap;
    va_start(ap, fmt);
    r = vprintf(fmt, ap);
    va_end(ap);
    return r;
}
