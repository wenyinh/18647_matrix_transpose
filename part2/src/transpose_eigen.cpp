#include "transpose.h"

#include <Eigen/SparseCore>
#include <algorithm>

void transpose(const CsrMatrix& input, CsrMatrix& output) {
    // https://libeigen.gitlab.io/eigen/docs-3.4/group__TutorialSparse.html
    using RowMatrix = Eigen::SparseMatrix<double, Eigen::RowMajor, int>;
    Eigen::Map<const RowMatrix> matrix(input.n, input.n, input.values.size(),
                                      input.row_ptr.data(), input.col_idx.data(), input.values.data());
    RowMatrix result = matrix.transpose();
    std::copy_n(result.outerIndexPtr(), output.row_ptr.size(), output.row_ptr.begin());
    std::copy_n(result.innerIndexPtr(), result.nonZeros(), output.col_idx.begin());
    std::copy_n(result.valuePtr(), result.nonZeros(), output.values.begin());
}
