#include "transpose.h"

void transpose(const double input[], double output[], std::size_t n) {
    for (std::size_t row = 0; row < n; row++) {
        for (std::size_t col = 0; col < n; col++) {
            output[col * n + row] = input[row * n + col];
        }
    }
}
