#include "transpose.h"

#include <omp.h>

#include <algorithm>
#include <charconv>
#include <chrono>
#include <iomanip>
#include <iostream>
#include <memory>
#include <string_view>

namespace {
constexpr std::size_t n = 4096;
constexpr std::size_t outer = 256;
constexpr std::size_t inner = 8;

bool positive_integer(std::string_view text, int& value) {
    const char* end = text.data() + text.size();
    auto result = std::from_chars(text.data(), end, value);
    return result.ec == std::errc{} && result.ptr == end && value > 0;
}

void initialize(double* input, double* output, bool parallel_touch) {
    // A serialized region lets the calling thread touch all pages. The parallel
    // case gives each worker the same contiguous row bands used in the benchmark.
#pragma omp parallel for if(parallel_touch) schedule(static)
    for (std::size_t row = 0; row < n; row += outer) {
        for (std::size_t i = row * n; i < (row + outer) * n; ++i) {
            input[i] = static_cast<double>(i + 1);
            output[i] = 0.0;
        }
    }
}

template<class RowBandWork>
void persistent_passes(int repeats, RowBandWork work) {
#pragma omp parallel
    {
        for (int pass = 0; pass < repeats; ++pass) {
#pragma omp for schedule(runtime) nowait
            for (std::size_t row = 0; row < n; row += outer) {
                work(row);
            }
            // The region join provides the final pass's barrier.
            if (pass + 1 < repeats) {
#pragma omp barrier
            }
        }
    }
}

void run_passes(std::string_view mode, const double* input, double* output, int repeats) {
    if (mode == "A") {
        for (int pass = 0; pass < repeats; ++pass) {
            transpose_two_levels(input, output, n, outer, inner);
        }
    } else if (mode == "B") {
        persistent_passes(repeats, [=](std::size_t row) {
            transpose_two_level_block_row(input, output, n, row, outer, inner);
        });
    } else if (mode == "copy") {
        persistent_passes(repeats, [=](std::size_t row) {
            std::copy_n(input + row * n, outer * n, output + row * n);
        });
    } else {
        persistent_passes(repeats, [](std::size_t row) {
            // Retain each assigned band without loading or storing matrix data.
            // This gives a scheduling/barrier reference with no memory workload.
            asm volatile("" : : "r"(row) : "memory");
        });
    }
}
}

int main(int argc, char* argv[]) {
    int threads = 0;
    int repeats = 0;
    const std::string_view mode = argc > 1 ? argv[1] : "";
    const std::string_view touch = argc > 4 ? argv[4] : "serial";
    if ((argc != 4 && argc != 5) ||
        (mode != "A" && mode != "B" && mode != "copy" && mode != "empty") ||
        (touch != "serial" && touch != "parallel") ||
        !positive_integer(argv[2], threads) || !positive_integer(argv[3], repeats)) {
        std::cerr << "Usage: transpose-ab A|B|copy|empty THREADS REPEATS [serial|parallel]\n";
        return 1;
    }
    omp_set_num_threads(threads);
    omp_set_schedule(omp_sched_static, 0);
    const int actual_threads = prepare_threads();
    if (actual_threads != threads || selected_unroll_factor() != 5) {
        std::cerr << "Expected " << threads << " threads and unroll factor 5, got "
                  << actual_threads << " and " << selected_unroll_factor() << '\n';
        return 1;
    }

    // No value initialization: initialize() must control the first writes.
    std::unique_ptr<double[]> input(new double[n * n]);
    std::unique_ptr<double[]> output(new double[n * n]);
    initialize(input.get(), output.get(), touch == "parallel");
    run_passes(mode, input.get(), output.get(), 1);
    std::fill_n(output.get(), n * n, 0.0);

    const auto start = std::chrono::steady_clock::now();
    run_passes(mode, input.get(), output.get(), repeats);
    const std::chrono::duration<double> elapsed = std::chrono::steady_clock::now() - start;

    for (std::size_t row = 0; row < n; ++row) {
        for (std::size_t col = 0; col < n; ++col) {
            const std::size_t index = mode == "copy" ? row * n + col : col * n + row;
            const double expected = mode == "empty" ? 0.0 : input[index];
            if (output[row * n + col] != expected) {
                std::cerr << "Incorrect output at (" << row << ", " << col << ")\n";
                return 1;
            }
        }
    }
    std::cout << mode << ' ' << actual_threads << ' ' << repeats << ' '
              << std::setprecision(12) << elapsed.count() << '\n';
}
