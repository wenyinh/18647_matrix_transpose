#include "transpose.h"

void transpose(const CsrMatrix& input, CsrMatrix& output) {
    int written = 0;
    output.row_ptr[0] = 0;
    for (int col = 0; col < input.n; col++) {
        for (int row = 0; row < input.n; row++) {
            for (int k = input.row_ptr[row]; k < input.row_ptr[row + 1]; k++) {
                if (input.col_idx[k] == col) {
                    output.col_idx[written] = row;
                    output.values[written] = input.values[k];
                    written++;
                }
            }
        }
        output.row_ptr[col + 1] = written;
    }
}
