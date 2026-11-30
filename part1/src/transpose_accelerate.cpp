#include "transpose.h"

#include <Accelerate/Accelerate.h>

void transpose(const double input[], double output[], std::size_t n) {
    // https://developer.apple.com/documentation/accelerate/vdsp_mtransd
    vDSP_mtransD(input, 1, output, 1, n, n);
}
