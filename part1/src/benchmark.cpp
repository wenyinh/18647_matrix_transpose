#include "transpose.h"

#include <chrono>
#include <cstddef>
#include <iostream>
#include <new>
#include <sstream>
#include <vector>

using namespace std;

int main(int argc, char* argv[]) {
    int size = 1024;
    if (argc > 1) {
        istringstream argument(argv[1]);
        argument >> size;
        if (argc > 2 || argument.fail() || !argument.eof() || size <= 0) {
            cerr << "Usage: " << argv[0] << " [positive matrix size]\n";
            return 1;
        }
    }

    const size_t n = size;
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

    transpose(input.data(), output.data(), n);  // Warm up in the process that takes the measurement.
    auto start = chrono::steady_clock::now();
    transpose(input.data(), output.data(), n);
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
    cout << '\n';
}
