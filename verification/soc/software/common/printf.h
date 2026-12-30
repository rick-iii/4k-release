// printf.h — minimal printf for the Rick-III SoC (no libc).
//
// Supported conversions: %c %s %d %u %x %X %p %%
// (no width/precision/flags, no float).

#ifndef PRINTF_H
#define PRINTF_H

#include <stdarg.h>

int printf(const char *fmt, ...);
int vprintf(const char *fmt, va_list ap);

#endif
