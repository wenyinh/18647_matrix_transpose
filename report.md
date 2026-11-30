# HW5 — Matrix transpose

## Running the experiments

Run from the directory containing the Makefile. The full experiment uses GNU Make, a C++17 compiler and Python 3.9 or later. On macOS, Apple Clang and Accelerate come with the Xcode Command Line Tools. With Homebrew installed, the following commands set up Eigen, OpenMP and the Python plotting environment, then run the three parts in order.

```bash
brew install eigen libomp pkgconf
python3 -m venv .venv
.venv/bin/python3 -m pip install -r requirements.txt
make
```

To run one part, use `make part1`, `make part2` or `make part3`. Each command takes new measurements and writes its PDF to `plots/`. Part 1 requires macOS. On Linux, Part 2 uses Eigen through `pkg-config`, and Part 3 uses a compiler with `-fopenmp`. `make clean` removes the binaries, measurement logs, assembly listings and generated plots.

For the optional GPU experiment, run `make bonus` from the project root on an ECE Linux machine with an NVIDIA GPU and the CUDA Toolkit. The target builds with `nvcc` and prints the results. It saves the log in `bonus/results/bonus-runs.log` after all sizes pass verification.

## Measurement

The results for Parts 1–3 come from the November 30, 2026 run on a 12-core Apple M3 Pro with Apple Clang 21.0.0. Each run uses a square matrix of doubles, times only the transpose, then checks the output against the input. The plots report effective bandwidth from the median of ten comparison runs. For dense matrices the logical byte count is `16 × N²`, counting one eight-byte read and one eight-byte write per element. For CSR it is twice the combined size of the row offsets, column indices and values. Extra memory traffic affects the measured time.

## Part 1 — Dense transpose

The baseline reads each input row in order and writes down a column of the output. The same two loops are compiled at `-O1` and `-O3`. The library version calls Apple Accelerate’s `vDSP_mtransD`.

At `-O1`, the inner loop loads and stores one double per iteration. At `-O3`, Apple Clang generated a main loop that copies eight doubles per iteration and a loop for the remainder. The stores still advance by a full output row. At `N = 4096`, the two compiler builds reached 3.22 and 3.23 GB/s, respectively. Accelerate reached 5.06 GB/s, or 1.57 times the `-O3` bandwidth. [Dense results](plots/plot-part1.pdf) · [Baseline assembly](part1/results/part1-O1.s) · [Optimized assembly](part1/results/part1-O3.s)

## Part 2 — CSR transpose

The input generator uses seed 647 and stores about 1% of the matrix entries. For each output row, the baseline scans all input rows and copies entries whose column matches that output row. The work scales as `O(N × (N + nnz))`, where `nnz` is the number of stored entries. The Eigen version maps the input CSR arrays, materializes the transpose in row-major sparse storage and copies the result into the output arrays.

Both compiler builds retain the column comparison and the three nested loops. On the nonmatching path, the `-O3` assembly reuses the end of the CSR row from a register. The repeated scans still dominate at `N = 4096`, with 166,949 stored entries. The `-O1` and `-O3` builds reached 0.0141 and 0.0136 GB/s, while Eigen reached 11.19 GB/s. [CSR results](plots/plot-part2.pdf) · [Baseline assembly](part2/results/part2-O1.s) · [Optimized assembly](part2/results/part2-O3.s)

## Part 3 — Automatic tuning

1. **Baseline.** Compile the sequential two-loop transpose at `-O3` with no explicit unrolling.
2. **Tiling.** Visit one square tile at a time so successive rows within the tile revisit nearby output locations. Test one blocking level (four loops) and two levels (six loops). Each outer width divides `N`, and each inner width divides its outer width. For each `N`, keep the fastest single-level and two-level configurations by median time over three runs.
3. **Unrolling.** An unroll factor `U` asks the compiler to group `U` iterations of the innermost column loop within one thread. For each selected tile configuration, try every integer from 1 to the smaller of 16 and the innermost tile width. Use five runs per candidate. `U = 1` keeps ordinary `-O3` optimization.
4. **OpenMP.** Distribute the outermost tile rows across threads. Each tile row writes a distinct band of output columns. Test thread counts and two static schedules. `static` assigns contiguous groups of tile rows, and `static,1` assigns tile rows round-robin. Warm the OpenMP team before timing. Choose by median time over three runs, then remeasure all six plotted approaches in shuffled order for ten rounds. [OpenMP worksharing loops](https://www.openmp.org/spec-html/5.1/openmpsu48.html)

**Configurations selected on the M3 Pro**

| N | One level (width, U) | Two levels (outer, inner, U) | OpenMP tile choice | Threads | Schedule | OpenMP GB/s |
|---:|---|---|---|---:|---|---:|
| 128 | 16, 5 | 64, 32, 6 | One level | 1 | `static` | 27.41 |
| 256 | 16, 6 | 64, 16, 2 | Two levels | 4 | `static,1` | 38.81 |
| 512 | 8, 5 | 64, 8, 4 | Two levels | 4 | `static,1` | 62.54 |
| 1024 | 8, 6 | 256, 16, 15 | One level | 6 | `static` | 63.27 |
| 1025 | 205, 10 | 205, 5, 5 | One level | 5 | `static` | 61.76 |
| 2048 | 4, 4 | 16, 4, 2 | Two levels | 12 | `static,1` | 34.42 |
| 4096 | 8, 6 | 8, 4, 1 | One level | 12 | `static,1` | 39.20 |

Before explicit unrolling, two-level tiling was faster than one level at five of the seven sizes. At `N = 4096`, one-level tiling raised bandwidth from 3.24 to 9.60 GB/s. Unrolling by six raised it to 9.65 GB/s, and using twelve threads on that same configuration raised it to 39.20 GB/s. At `N = 128`, the selected OpenMP run reached 27.41 GB/s compared with 42.23 GB/s for the same serial configuration. The small matrix offered too little work to recover the parallel overhead in this run. [Tuning results](plots/plot-part3.pdf) · [Final comparison log](part3/results/part3-openmp-runs.log)

## Bonus — Dense transpose on a GPU

The CUDA kernel assigns one matrix element to each thread. A block covers 32 columns and 8 rows. Thread `(row, col)` reads `A[row * N + col]` and writes `B[col * N + row]`. Each thread owns one output element, so the threads can work independently. Neighboring threads read adjacent doubles and write to addresses `N` doubles apart. The grid rounds up in each dimension. A bounds check handles partial blocks, including the last row and column for `N = 1025`. [CUDA kernel](bonus/src/transpose_cuda.cu)

The benchmark uses the same seven sizes as Part 1. After one warm-up, CUDA events time ten kernel launches individually. Both host–device copies occur outside the timed region. After the last run, the CPU checks every output element. The log reports each kernel time and the effective bandwidth computed from the median. The ECE GPU run is pending. [CUDA event timing](https://docs.nvidia.com/cuda/cuda-c-best-practices-guide/index.html#using-cuda-gpu-timers)
