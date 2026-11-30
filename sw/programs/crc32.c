// CRC-32 (IEEE 802.3) of a known string: byte loads, shifts, xor, branches.
#include "soc.h"

__attribute__((noinline)) static uint32_t crc32(const char *s) {
    uint32_t crc = 0xFFFFFFFFu;
    while (*s) {
        crc ^= (uint8_t)*s++;
        for (int k = 0; k < 8; k++) crc = (crc >> 1) ^ (0xEDB88320u & -(crc & 1u));
    }
    return ~crc;
}

int main(void) {
    static char msg[] = "The quick brown fox jumps over the lazy dog";  // writable: not folded at compile time
    uint32_t c = crc32(msg);
    puts_("crc32 = "); print_hex(c); puts_("\n");
    if (c != 0x414FA339u) return 1;
    puts_("crc32 OK\n");
    return 0;
}
