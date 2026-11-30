#include "transpose.h"

#include <omp.h>

using std::size_t;

int prepare_threads() {
    // Start the team before timing the transpose.
    omp_set_dynamic(0);
    int threads = 1;
#pragma omp parallel
    {
#pragma omp master
        threads = omp_get_num_threads();
    }
    return threads;
}

void transpose_one_level(const double input[], double output[], size_t n, size_t block) {
    // Each iteration owns one input row band and the corresponding output columns.
    // https://www.openmp.org/spec-html/5.1/openmpsu48.html
#pragma omp parallel for schedule(runtime)
    for (size_t row = 0; row < n; row += block) {
        transpose_one_block_row(input, output, n, row, block);
    }
}

void transpose_two_levels(const double input[], double output[], size_t n, size_t outer, size_t inner) {
#pragma omp parallel for schedule(runtime)
    for (size_t row = 0; row < n; row += outer) {
        transpose_two_level_block_row(input, output, n, row, outer, inner);
    }
}
