#include "transpose.h"

#include <algorithm>
#include <chrono>
#include <iostream>
#include <limits>
#include <new>
#include <random>
#include <sstream>
#include <stdexcept>

using namespace std;

static CsrMatrix make_input(int n) {
    CsrMatrix input(n);
    mt19937 random(647);
    // About 1% of positions are stored. Visiting columns in order produces sorted CSR.
    for (int row = 0; row < n; row++) {
        for (int col = 0; col < n; col++) {
            if (random() % 100 == 0) {
                input.col_idx.push_back(col);
                input.values.push_back(1.0 + input.values.size());
            }
        }
        if (input.values.size() > numeric_limits<int>::max()) {
            throw length_error("Too many nonzeros for the CSR index type.");
        }
        input.row_ptr[row + 1] = static_cast<int>(input.values.size());
    }
    return input;
}

static bool is_transpose(const CsrMatrix& input, const CsrMatrix& output) {
    const int nnz = static_cast<int>(input.values.size());
    if (output.row_ptr.front() != 0 || output.row_ptr.back() != nnz ||
        !is_sorted(output.row_ptr.begin(), output.row_ptr.end())) {
        return false;
    }
    // Check each (row, col, value) against the next entry in output row col.
    vector<int> next = output.row_ptr;
    for (int row = 0; row < input.n; row++) {
        for (int k = input.row_ptr[row]; k < input.row_ptr[row + 1]; k++) {
            const int col = input.col_idx[k];
            const int pos = next[col];
            if (pos >= output.row_ptr[col + 1] ||
                output.col_idx[pos] != row || output.values[pos] != input.values[k]) {
                return false;
            }
            next[col]++;
        }
    }
    return true;
}

int main(int argc, char* argv[]) {
    int n = 1024;
    if (argc > 1) {
        istringstream argument(argv[1]);
        argument >> n;
        if (argc > 2 || argument.fail() || !argument.eof() || n <= 0) {
            cerr << "Usage: " << argv[0] << " [positive matrix size]\n";
            return 1;
        }
    }

    try {
        CsrMatrix input = make_input(n);
        const size_t nnz = input.values.size();
        CsrMatrix output(n, nnz);

        transpose(input, output);  // Warm up the library and buffers before timing.
        auto start = chrono::steady_clock::now();
        transpose(input, output);
        chrono::duration<double> elapsed = chrono::steady_clock::now() - start;
        double seconds = elapsed.count();

        if (!is_transpose(input, output)) {
            cerr << "Incorrect CSR transpose.\n";
            return 1;
        }
        const size_t csr_bytes = input.row_ptr.size() * sizeof(int) + nnz * (sizeof(int) + sizeof(double));
        const size_t bytes = 2 * csr_bytes;  // Read the input and write the output.
        cout << "N = " << n << ", transpose verified, time = " << seconds << " s";
        if (seconds > 0) {
            cout << ", bandwidth = " << bytes / 1e9 / seconds << " GB/s";
        }
        cout << ", nnz = " << nnz << ", bytes = " << bytes << '\n';
    } catch (const bad_alloc&) {
        cerr << "Not enough memory for both matrices.\n";
        return 1;
    } catch (const length_error& error) {
        cerr << error.what() << '\n';
        return 1;
    } catch (const runtime_error& error) {
        cerr << error.what() << '\n';
        return 1;
    }
}
