#include "transpose.h"

#include <mkl.h>
#include <algorithm>
#include <stdexcept>
#include <string>

struct MklMatrix {
    sparse_matrix_t handle = nullptr;

    ~MklMatrix() {
        if (handle) {
            mkl_sparse_destroy(handle);
        }
    }
};

static void check(sparse_status_t status, const char* operation) {
    if (status != SPARSE_STATUS_SUCCESS) {
        throw std::runtime_error(std::string(operation) + " failed (MKL status " + std::to_string(status) + ")");
    }
}

void transpose(const CsrMatrix& input, CsrMatrix& output) {
    if (input.values.empty()) {
        std::fill(output.row_ptr.begin(), output.row_ptr.end(), 0);
        return;
    }

    MklMatrix source, result;
    // oneMKL borrows these arrays through a mutable C interface. Only the result is reordered.
    int* offsets = const_cast<int*>(input.row_ptr.data());
    check(mkl_sparse_d_create_csr(&source.handle, SPARSE_INDEX_BASE_ZERO, input.n, input.n,
                                  offsets, offsets + 1, const_cast<int*>(input.col_idx.data()),
                                  const_cast<double*>(input.values.data())), "Create CSR");
    check(mkl_sparse_convert_csr(source.handle, SPARSE_OPERATION_TRANSPOSE, &result.handle), "Transpose CSR");
    check(mkl_sparse_order(result.handle), "Sort output columns");

    sparse_index_base_t base;
    MKL_INT rows, cols, *starts, *ends, *indices;
    double* values;
    check(mkl_sparse_d_export_csr(result.handle, &base, &rows, &cols, &starts, &ends, &indices, &values),
          "Export CSR");
    output.row_ptr[0] = 0;
    for (int row = 0; row < rows; row++) {
        int offset = output.row_ptr[row];
        int count = ends[row] - starts[row];
        std::copy_n(indices + starts[row], count, output.col_idx.begin() + offset);
        std::copy_n(values + starts[row], count, output.values.begin() + offset);
        output.row_ptr[row + 1] = offset + count;
    }
}
