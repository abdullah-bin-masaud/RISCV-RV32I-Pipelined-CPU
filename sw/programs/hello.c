#include "soc.h"

int main(void) {
    puts_("Hello from a 5-stage pipelined RV32I CPU!\n");
    uint32_t c = CYCLE, i = INSTRET;  // sample both counters at the same point
    puts_("cycles: ");
    print_uint(c);
    puts_(", instructions retired: ");
    print_uint(i);
    puts_("\n");
    return 0;
}
