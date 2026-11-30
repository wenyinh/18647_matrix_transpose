#include "transpose.h"
#include <unroll_factor.h>

using std::size_t;

int selected_unroll_factor() {
    return unroll_factor;
}

static void transpose_tile(const double input[], double output[], size_t n,
                           size_t first_row, size_t first_col, size_t width) {
    for (size_t row = first_row; row < first_row + width; row++) {
        if constexpr (unroll_factor > 1) {
            // https://gcc.gnu.org/onlinedocs/gcc/Loop-Specific-Pragmas.html
#pragma GCC unroll unroll_factor
            for (size_t col = first_col; col < first_col + width; col++) {
                output[col * n + row] = input[row * n + col];
            }
        } else {
            for (size_t col = first_col; col < first_col + width; col++) {
                output[col * n + row] = input[row * n + col];
            }
        }
    }
}

void transpose_one_block_row(const double input[], double output[], size_t n, size_t row, size_t block) {
    for (size_t col = 0; col < n; col += block) {
        transpose_tile(input, output, n, row, col, block);
    }
}

void transpose_two_level_block_row(const double input[], double output[], size_t n,
                                   size_t row, size_t outer, size_t inner) {
    for (size_t outer_col = 0; outer_col < n; outer_col += outer) {
        for (size_t inner_row = row; inner_row < row + outer; inner_row += inner) {
            for (size_t inner_col = outer_col; inner_col < outer_col + outer; inner_col += inner) {
                transpose_tile(input, output, n, inner_row, inner_col, inner);
            }
        }
    }
}
