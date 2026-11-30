#pragma once

#include <cstddef>
#include <vector>

struct CsrMatrix {
    int n;
    std::vector<int> row_ptr;
    std::vector<int> col_idx;
    std::vector<double> values;

    explicit CsrMatrix(int size, std::size_t nnz = 0)
        : n(size), row_ptr(static_cast<std::size_t>(size) + 1), col_idx(nnz), values(nnz) {}
};

// Input and output are separate square CSR matrices with space for the same nnz.
void transpose(const CsrMatrix& input, CsrMatrix& output);
