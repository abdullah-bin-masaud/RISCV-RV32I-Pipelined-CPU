// Iterative and recursive Fibonacci: exercises loops, function calls, the stack and jalr returns.
#include "soc.h"

static uint32_t fib_iter(uint32_t n) {
    uint32_t a = 0, b = 1;
    while (n--) { uint32_t t = a + b; a = b; b = t; }
    return a;
}

static uint32_t fib_rec(uint32_t n) { return n < 2 ? n : fib_rec(n - 1) + fib_rec(n - 2); }

int main(void) {
    uint32_t a = fib_iter(30), b = fib_rec(15);
    puts_("fib_iter(30) = "); print_uint(a); puts_("\n");
    puts_("fib_rec(15)  = "); print_uint(b); puts_("\n");
    if (a != 832040u) return 1;
    if (b != 610u) return 2;
    puts_("fibonacci OK\n");
    return 0;
}
