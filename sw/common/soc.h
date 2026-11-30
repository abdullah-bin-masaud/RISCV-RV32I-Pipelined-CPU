// Memory-mapped I/O of the SoC (see rtl/soc.sv) and a few tiny helpers. No libc.
#ifndef SOC_H
#define SOC_H
#include <stdint.h>

#define UART_TX  (*(volatile uint32_t *)0x10000000u)
#define CYCLE    (*(volatile uint32_t *)0x10000008u)
#define INSTRET  (*(volatile uint32_t *)0x1000000Cu)

static inline void putc_(char c) { UART_TX = (uint32_t)c; }
static inline void puts_(const char *s) { while (*s) putc_(*s++); }

void print_uint(uint32_t v);
void print_hex(uint32_t v);
#endif
