#include "transpose.h"

using std::size_t;

int prepare_threads() {
    return 0;  // Serial benchmark.
}

void transpose_one_level(const double input[], double output[], size_t n, size_t block) {
    for (size_t row = 0; row < n; row += block) {
        transpose_one_block_row(input, output, n, row, block);
    }
}

void transpose_two_levels(const double input[], double output[], size_t n, size_t outer, size_t inner) {
    for (size_t row = 0; row < n; row += outer) {
        transpose_two_level_block_row(input, output, n, row, outer, inner);
    }
}
