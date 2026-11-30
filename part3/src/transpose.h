#pragma once

#include <cstddef>

void transpose(const double input[], double output[], std::size_t n);
// For tiled runs, each positive tile size must divide the side length of its parent.
void transpose_one_level(const double input[], double output[], std::size_t n, std::size_t block);
void transpose_two_levels(const double input[], double output[], std::size_t n,
                          std::size_t outer, std::size_t inner);

void transpose_one_block_row(const double input[], double output[], std::size_t n,
                             std::size_t row, std::size_t block);
void transpose_two_level_block_row(const double input[], double output[], std::size_t n,
                                   std::size_t row, std::size_t outer, std::size_t inner);
int selected_unroll_factor();
int prepare_threads();
