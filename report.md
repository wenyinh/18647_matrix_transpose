# HW5 — Matrix transpose

## Running the experiments

Run the CPU experiments from the project directory on `ece001` with GNU Make, GCC with OpenMP, and Python 3.9 or later. The assignment lists Intel MKL for both dense and sparse transpose on Intel processors. Parts 1 and 2 use its sequential, 32-bit-index (LP64) libraries. Part 3 uses GCC's OpenMP runtime. [Assignment](https://canvas.cmu.edu/courses/54903/assignments/1048118)

```bash
make setup
source .venv/bin/activate
make
```

`make setup` creates `.venv` using the current Python when it is at least 3.9. On `ece001`, the system `python3` is 3.6.8, so setup selects the installed Python 3.11.13. After activation, `make` uses `python3` from the current environment. An existing environment with the dependencies can run `make` directly. The build uses oneMKL from `MKLROOT` or a standard Intel installation under `/opt/intel`. If the headers are missing there, setup installs Intel's `mkl-devel` package in the new environment.

When the AFS home directory has limited space, place the environment on the local disk of `ece001`. From the same project directory, run the following commands once per new environment.

```bash
scratch=$(mktemp -d)
make setup VENV="$scratch/.venv"
source "$scratch/.venv/bin/activate"
make
```

Each part can also be run on its own with `make part1`, `make part2` or `make part3`. Each target takes fresh measurements and writes its PDF to `plots/`. `make clean` removes the binaries, measurement logs, assembly listings and generated plots.

For the optional GPU experiment, run `make bonus` from the project root on an ECE Linux machine with an NVIDIA GPU and the CUDA Toolkit. The target builds with `nvcc` and prints the results. It saves the log in `bonus/results/bonus-runs.log` after all sizes pass verification.

## Measurement

The November 30, 2026 run used `ece001`, with two Intel Xeon E5-2620 v3 processors at 2.40 GHz, 12 physical cores and 24 logical CPUs in total. GCC 8.5.0 compiled the C++ code. Parts 1 and 2 linked against the sequential LP64 libraries from Intel oneMKL 2026.2.2. To fit the home-directory quota, the Python environment, compiler output and benchmarks used the machine's temporary disk. The source files were verified against Git commit `06991f7`.

All three CPU experiments use square matrices of doubles with side lengths 128, 256, 512, 1024, 1025, 2048 and 4096. Parts 1 and 2 warm up each implementation in the same process before measuring it, then check the output against the input. The plots report effective bandwidth from the median of ten comparison runs. For dense matrices the logical byte count is `16 × N²`, counting one eight-byte read and one eight-byte write per element. For CSR it is twice the combined size of the row offsets, column indices and values.

## Part 1 — Dense transpose

The baseline reads each input row in order and writes down a column of the output. GCC compiles the same two loops at `-O1` and `-O3`. The library version calls `mkl_domatcopy('R', 'T', ...)` to transpose the row-major matrix directly into a separate output buffer, with a scale factor of one. [Intel dense transpose](https://www.intel.com/content/www/us/en/docs/onemkl/developer-reference-c/2024-1/mkl-omatcopy.html)

At `-O1`, the inner loop uses `movsd` to load and store one double at a time. At `-O3`, GCC checks for overlap and uses `movupd` to load two consecutive doubles on the fast path. It writes them separately with `movlpd` and `movhpd`, a full output row apart. A scalar instruction handles an odd final element. [Baseline assembly](part1/results/part1-O1.s) · [Optimized assembly](part1/results/part1-O3.s)

At `N = 4096`, the `-O1` and `-O3` baselines reached 0.724 and 0.725 GB/s. Reading two values per instruction offered little improvement while the writes were still strided. Sequential oneMKL reached 1.247 GB/s, 1.72 times the `-O3` bandwidth. [Dense results](plots/plot-part1.pdf)

## Part 2 — CSR transpose

The input generator uses seed 647 and stores about 1% of the matrix entries. For each output row, the baseline scans all input rows and copies entries whose column matches that output row. The work scales as `O(N × (N + nnz))`, where `nnz` is the number of stored entries. The oneMKL version wraps the input CSR arrays and calls `mkl_sparse_convert_csr` with `SPARSE_OPERATION_TRANSPOSE`. It sorts the output column indices and copies the CSR arrays into the caller's buffers. All of these steps are timed. [Intel sparse transpose](https://www.intel.com/content/www/us/en/docs/onemkl/developer-reference-c/2026-2/mkl-sparse-convert-csr.html)

On the common path where the column does not match, `-O1` reloads the row-offset pointer and compares against a row end in memory. At `-O3`, GCC holds that end in `%edx` and the column-index pointer in `%rcx` while scanning the row. Both versions still scan all entries for each output row. At `N = 4096`, the matrix had 166,949 stored entries. The two baselines reached 0.00494 and 0.00602 GB/s, and oneMKL reached 0.451 GB/s, 75.0 times the `-O3` bandwidth. [CSR results](plots/plot-part2.pdf) · [Baseline assembly](part2/results/part2-O1.s) · [Optimized assembly](part2/results/part2-O3.s)

## Part 3 — Automatic tuning

1. **Baseline.** Compile the sequential two-loop transpose at `-O3` with no explicit unrolling.
2. **Tiling.** Visit one square tile at a time so successive rows within the tile revisit nearby output locations. Test one blocking level (four loops) and two levels (six loops). Each outer width divides `N`, and each inner width divides its outer width. For each `N`, keep the fastest single-level and two-level configurations by median time over three runs.
3. **Unrolling.** An unroll factor `U` asks the compiler to group `U` iterations of the innermost column loop within one thread. For each selected tile configuration, try every integer from 1 to the smaller of 16 and the innermost tile width. Use five runs per candidate. `U = 1` keeps ordinary `-O3` optimization.
4. **OpenMP.** Distribute the outermost tile rows across threads. Each tile row writes a distinct band of output columns. Test thread counts and two static schedules. `static` assigns contiguous groups of tile rows, and `static,1` assigns tile rows round-robin. Warm the OpenMP team before timing. Choose by median time over three runs, then remeasure all six plotted approaches in shuffled order for ten rounds. [OpenMP worksharing loops](https://www.openmp.org/spec-html/5.1/openmpsu48.html)

On `ece001`, `static` won the OpenMP search at all seven sizes. The table shows the tile widths and unroll factor `U` selected for each serial kernel, the kernel chosen for OpenMP, and the OpenMP bandwidth in the final ten rounds. [Tiling log](part3/results/part3-tiling-runs.log) · [Unrolling log](part3/results/part3-unroll-runs.log) · [OpenMP log](part3/results/part3-openmp-runs.log)

| N | One level (width, U) | Two levels (outer × inner, U) | OpenMP tile choice | Threads | OpenMP GB/s |
|---:|---|---|---|---:|---:|
| 128 | 16, 15 | 32 × 16, 12 | Two levels | 2 | 5.37 |
| 256 | 8, 7 | 16 × 8, 1 | One level | 4 | 8.31 |
| 512 | 8, 7 | 128 × 8, 8 | One level | 12 | 10.14 |
| 1024 | 8, 3 | 512 × 8, 2 | One level | 12 | 9.49 |
| 1025 | 5, 1 | 205 × 5, 3 | One level | 16 | 9.18 |
| 2048 | 8, 5 | 256 × 8, 6 | Two levels | 8 | 8.58 |
| 4096 | 8, 7 | 256 × 8, 5 | Two levels | 16 | 8.59 |

Before unrolling, two-level tiling outperformed one-level tiling at five of seven sizes. At `N = 4096`, the sequential baseline reached 0.618 GB/s. Two-level tiling reached 2.239 GB/s, and adding `U = 5` brought it to 2.243 GB/s. Running that kernel with 16 threads reached 8.585 GB/s, or 3.83 times its serial bandwidth and 13.90 times the baseline. For `N = 128`, the serial two-level kernel with `U = 12` reached 7.52 GB/s, ahead of the two-thread result of 5.37 GB/s. [Part 3 comparison plot](plots/plot-part3.pdf)

## Bonus — Dense transpose on a GPU

The CUDA kernel assigns one matrix element to each thread. A block covers 32 columns and 8 rows. Thread `(row, col)` reads `A[row * N + col]` and writes `B[col * N + row]`. Each thread owns one output element, so the threads can work independently. Neighboring threads read adjacent doubles and write to addresses `N` doubles apart. The grid rounds up in each dimension. A bounds check handles partial blocks, including the last row and column for `N = 1025`. [CUDA kernel](bonus/src/transpose_cuda.cu)

The benchmark uses the same seven sizes as Part 1. After one warm-up, CUDA events time ten kernel launches individually. Both host–device copies occur outside the timed region. After the last run, the CPU checks every output element. The log reports each kernel time and the effective bandwidth computed from the median. The ECE GPU run is pending. [CUDA event timing](https://docs.nvidia.com/cuda/cuda-c-best-practices-guide/index.html#using-cuda-gpu-timers)
