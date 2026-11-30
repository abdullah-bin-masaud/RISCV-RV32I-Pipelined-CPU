// 8x8 signed integer matrix multiply (software multiply), checked with the trace identity
// trace(A*B) = sum_ij A[i][j] * B[j][i].
#include "soc.h"

#define N 8
static int32_t A[N][N], B[N][N], C[N][N];

int main(void) {
    for (int i = 0; i < N; i++)
        for (int j = 0; j < N; j++) { A[i][j] = i - 2 * j + 3; B[i][j] = (i * 3 + j) % 7 - 3; }
    for (int i = 0; i < N; i++)
        for (int j = 0; j < N; j++) {
            int32_t s = 0;
            for (int k = 0; k < N; k++) s += A[i][k] * B[k][j];
            C[i][j] = s;
        }
    int32_t trace = 0, check = 0;
    for (int i = 0; i < N; i++) trace += C[i][i];
    for (int i = 0; i < N; i++)
        for (int j = 0; j < N; j++) check += A[i][j] * B[j][i];
    puts_("trace(A*B) = "); print_hex((uint32_t)trace); puts_("\n");
    if (trace != check) return 1;
    if (trace != 26 || C[0][0] != 19 || C[7][7] != -2) return 2;  // reference values computed in Python
    puts_("matmul OK\n");
    return 0;
}
