// Sieve of Eratosthenes up to 2000 with a byte array: sb/lbu traffic and nested loops.
#include "soc.h"

#define LIMIT 2000
static uint8_t composite[LIMIT + 1];

int main(void) {
    uint32_t count = 0, last = 0;
    for (uint32_t i = 2; i <= LIMIT; i++) {
        if (composite[i]) continue;
        count++; last = i;
        for (uint32_t j = i + i; j <= LIMIT; j += i) composite[j] = 1;
    }
    puts_("primes <= 2000: "); print_uint(count); puts_(", largest "); print_uint(last); puts_("\n");
    if (count != 303u || last != 1999u) return 1;
    puts_("primes OK\n");
    return 0;
}
