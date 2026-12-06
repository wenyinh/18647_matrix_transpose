#include "transpose.h"

#include <omp.h>

#include <algorithm>
#include <charconv>
#include <chrono>
#include <iomanip>
#include <iostream>
#include <string_view>
#include <vector>

namespace {
constexpr std::size_t n = 4096;
constexpr std::size_t outer = 256;
constexpr std::size_t inner = 8;

bool positive_integer(std::string_view text, int& value) {
    const char* end = text.data() + text.size();
    auto result = std::from_chars(text.data(), end, value);
    return result.ec == std::errc{} && result.ptr == end && value > 0;
}

template<bool contiguous_copy>
void persistent_passes(const double* input, double* output, int repeats) {
#pragma omp parallel
    {
        for (int pass = 0; pass < repeats; ++pass) {
#pragma omp for schedule(runtime) nowait
            for (std::size_t row = 0; row < n; row += outer) {
                if constexpr (contiguous_copy) {
                    std::copy_n(input + row * n, outer * n, output + row * n);
                } else {
                    transpose_two_level_block_row(input, output, n, row, outer, inner);
                }
            }
            // Match A's end-of-transpose synchronization. The region join covers the last pass.
            if (pass + 1 < repeats) {
#pragma omp barrier
            }
        }
    }
}
}

int main(int argc, char* argv[]) {
    int threads = 0;
    int repeats = 0;
    const std::string_view mode = argc > 1 ? argv[1] : "";
    if (argc != 4 || (mode != "A" && mode != "B" && mode != "copy") ||
        !positive_integer(argv[2], threads) || !positive_integer(argv[3], repeats)) {
        std::cerr << "Usage: transpose-ab A|B|copy THREADS REPEATS\n";
        return 1;
    }
    omp_set_num_threads(threads);
    omp_set_schedule(omp_sched_static, 0);  // Contiguous bands, as in the original static sweep.
    std::vector<double> input(n * n), output(n * n);
    for (std::size_t i = 0; i < input.size(); ++i) {
        input[i] = static_cast<double>(i + 1);
    }
    const int actual_threads = prepare_threads();  // Disables dynamic teams and warms the worker pool.
    if (actual_threads != threads || selected_unroll_factor() != 5) {
        std::cerr << "Expected " << threads << " threads and unroll factor 5, got "
                  << actual_threads << " and " << selected_unroll_factor() << '\n';
        return 1;
    }
    if (mode == "copy") {
        persistent_passes<true>(input.data(), output.data(), 1);
    } else {
        transpose_two_levels(input.data(), output.data(), n, outer, inner);
    }
    // A warm-up result must not pass the correctness check if the timed work is skipped.
    std::fill(output.begin(), output.end(), 0.0);

    const auto start = std::chrono::steady_clock::now();
    if (mode == "A") {
        for (int pass = 0; pass < repeats; ++pass) {
            transpose_two_levels(input.data(), output.data(), n, outer, inner);
        }
    } else if (mode == "B") {
        persistent_passes<false>(input.data(), output.data(), repeats);
    } else {
        persistent_passes<true>(input.data(), output.data(), repeats);
    }
    const std::chrono::duration<double> elapsed = std::chrono::steady_clock::now() - start;

    for (std::size_t row = 0; row < n; ++row) {
        for (std::size_t col = 0; col < n; ++col) {
            const std::size_t index = mode == "copy" ? row * n + col : col * n + row;
            if (output[row * n + col] != input[index]) {
                std::cerr << "Incorrect output at (" << row << ", " << col << ")\n";
                return 1;
            }
        }
    }
    std::cout << mode << ' ' << actual_threads << ' ' << repeats << ' '
              << std::setprecision(12) << elapsed.count() << '\n';
}
