// Sort 64 pseudo-random numbers (insertion sort) and verify order and checksum.
#include "soc.h"

#define N 64
static int32_t data[N];

int main(void) {
    uint32_t x = 12345u, sum_before = 0, sum_after = 0;
    for (int i = 0; i < N; i++) {
        x = x * 1103515245u + 12345u;            // LCG (uses software multiply)
        data[i] = (int32_t)(x >> 8) - (1 << 22);  // mix of negative and positive values
        sum_before += (uint32_t)data[i];
    }
    for (int i = 1; i < N; i++) {
        int32_t key = data[i];
        int j = i - 1;
        while (j >= 0 && data[j] > key) { data[j + 1] = data[j]; j--; }
        data[j + 1] = key;
    }
    for (int i = 0; i < N; i++) sum_after += (uint32_t)data[i];
    for (int i = 1; i < N; i++)
        if (data[i - 1] > data[i]) return 1;
    if (sum_before != sum_after) return 2;
    puts_("sorted 64 signed values, min = "); print_hex((uint32_t)data[0]);
    puts_(", max = "); print_hex((uint32_t)data[N - 1]); puts_("\nsort OK\n");
    return 0;
}
