#include "transpose.h"

#include <mkl.h>

void transpose(const double input[], double output[], std::size_t n) {
    mkl_domatcopy('R', 'T', n, n, 1.0, input, n, output, n);
}
