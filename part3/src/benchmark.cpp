#include "transpose.h"

#include <chrono>
#include <cstddef>
#include <iostream>
#include <new>
#include <sstream>
#include <vector>

using namespace std;

int main(int argc, char* argv[]) {
    int sizes[] = {1024, 0, 0};  // Matrix, outer (or only) tile, inner tile.
    if (argc > 4) {
        cerr << "Usage: " << argv[0] << " [N [block [inner]]]\n";
        return 1;
    }
    for (int i = 1; i < argc; i++) {
        istringstream argument(argv[i]);
        argument >> sizes[i - 1];
        if (argument.fail() || !argument.eof() || sizes[i - 1] <= 0) {
            cerr << "Matrix and tile sizes must be positive integers.\n";
            return 1;
        }
    }

    const size_t n = sizes[0];
    const size_t outer = sizes[1];
    const size_t inner = sizes[2];
    if (outer && n % outer != 0) {
        cerr << "The tile size must divide N.\n";
        return 1;
    }
    if (inner && outer % inner != 0) {
        cerr << "The inner tile size must divide the outer tile size.\n";
        return 1;
    }
    vector<double> input, output;
    if (n > input.max_size() / n) {
        cerr << "Matrix is too large.\n";
        return 1;
    }
    const size_t elements = n * n;
    try {
        input.resize(elements);
        output.resize(elements);
    } catch (const bad_alloc&) {
        cerr << "Not enough memory for both matrices.\n";
        return 1;
    }

    for (size_t i = 0; i < elements; i++) {
        input[i] = i + 1;
    }

    int threads = prepare_threads();
    auto start = chrono::steady_clock::now();
    if (inner) {
        transpose_two_levels(input.data(), output.data(), n, outer, inner);
    } else if (outer) {
        transpose_one_level(input.data(), output.data(), n, outer);
    } else {
        transpose(input.data(), output.data(), n);
    }
    chrono::duration<double> elapsed = chrono::steady_clock::now() - start;
    double seconds = elapsed.count();

    for (size_t row = 0; row < n; row++) {
        for (size_t col = 0; col < n; col++) {
            if (output[row * n + col] != input[col * n + row]) {
                cerr << "Incorrect transpose at (" << row << ", " << col << ")\n";
                return 1;
            }
        }
    }

    cout << "N = " << n << ", transpose verified, time = " << seconds << " s";
    if (seconds > 0.0) {
        double gigabytes = 2.0 * elements * sizeof(double) / 1e9;
        cout << ", bandwidth = " << gigabytes / seconds << " GB/s";
    }
    if (inner) {
        cout << ", outer = " << outer << ", inner = " << inner;
    } else if (outer) {
        cout << ", block = " << outer;
    }
    int unroll = selected_unroll_factor();
    if (unroll) {
        cout << ", unroll = " << unroll;
    }
    if (threads) {
        cout << ", threads = " << threads;
    }
    cout << '\n';
}
