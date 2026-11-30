# HW5 — Matrix transpose

## Running the experiments

Run the CPU experiments from the project directory on `ece001` with GNU Make, GCC with OpenMP, and Python 3.9 or later. The assignment lists Intel MKL for both dense and sparse transpose on Intel processors. Parts 1 and 2 use its sequential, 32-bit-index (LP64) libraries. Part 3 uses GCC's OpenMP runtime. [Assignment](https://canvas.cmu.edu/courses/54903/assignments/1048118)

```bash
make setup
source .venv/bin/activate
make
```

`make setup` creates `.venv` and installs the Python plotting dependencies. It uses the oneMKL installation selected by `MKLROOT` or the standard Intel installation under `/opt/intel`. If the headers are missing there, it installs Intel's `mkl-devel` package in the new environment. To use an existing environment with the dependencies, activate it and run `make` directly. Make runs `python3` from the current shell's `PATH` by default. Use `PYTHON=python3.11` on the Make command line to select another interpreter.

Each part can also be run on its own with `make part1`, `make part2` or `make part3`. Each target takes fresh measurements and writes its PDF to `plots/`. `make clean` removes the binaries, measurement logs, assembly listings and generated plots.

For the optional GPU experiment, run `make bonus` from the project root on an ECE Linux machine with an NVIDIA GPU and the CUDA Toolkit. The target builds with `nvcc` and prints the results. It saves the log in `bonus/results/bonus-runs.log` after all sizes pass verification.

## Measurement

All three CPU experiments use square matrices of doubles with side lengths 128, 256, 512, 1024, 1025, 2048 and 4096. Parts 1 and 2 warm up each implementation in the same process before measuring it, then check the output against the input. The plots report effective bandwidth from the median of ten comparison runs. For dense matrices the logical byte count is `16 × N²`, counting one eight-byte read and one eight-byte write per element. For CSR it is twice the combined size of the row offsets, column indices and values.

## Part 1 — Dense transpose

The baseline reads each input row in order and writes down a column of the output. GCC compiles the same two loops at `-O1` and `-O3`. The library version calls `mkl_domatcopy('R', 'T', ...)` to transpose the row-major matrix directly into a separate output buffer, with a scale factor of one. [Intel dense transpose](https://www.intel.com/content/www/us/en/docs/onemkl/developer-reference-c/2024-1/mkl-omatcopy.html)

## Part 2 — CSR transpose

The input generator uses seed 647 and stores about 1% of the matrix entries. For each output row, the baseline scans all input rows and copies entries whose column matches that output row. The work scales as `O(N × (N + nnz))`, where `nnz` is the number of stored entries. The oneMKL version wraps the input CSR arrays and calls `mkl_sparse_convert_csr` with `SPARSE_OPERATION_TRANSPOSE`. It sorts the output column indices and copies the CSR arrays into the caller's buffers. All of these steps are timed. [Intel sparse transpose](https://www.intel.com/content/www/us/en/docs/onemkl/developer-reference-c/2026-2/mkl-sparse-convert-csr.html)

## Part 3 — Automatic tuning

1. **Baseline.** Compile the sequential two-loop transpose at `-O3` with no explicit unrolling.
2. **Tiling.** Visit one square tile at a time so successive rows within the tile revisit nearby output locations. Test one blocking level (four loops) and two levels (six loops). Each outer width divides `N`, and each inner width divides its outer width. For each `N`, keep the fastest single-level and two-level configurations by median time over three runs.
3. **Unrolling.** An unroll factor `U` asks the compiler to group `U` iterations of the innermost column loop within one thread. For each selected tile configuration, try every integer from 1 to the smaller of 16 and the innermost tile width. Use five runs per candidate. `U = 1` keeps ordinary `-O3` optimization.
4. **OpenMP.** Distribute the outermost tile rows across threads. Each tile row writes a distinct band of output columns. Test thread counts and two static schedules. `static` assigns contiguous groups of tile rows, and `static,1` assigns tile rows round-robin. Warm the OpenMP team before timing. Choose by median time over three runs, then remeasure all six plotted approaches in shuffled order for ten rounds. [OpenMP worksharing loops](https://www.openmp.org/spec-html/5.1/openmpsu48.html)

The tuner repeats the search on the machine where it runs. It records both selected tile configurations, their unroll factors and the winning OpenMP thread count and schedule for each matrix size. [Final comparison log](part3/results/part3-openmp-runs.log)

## Bonus — Dense transpose on a GPU

The CUDA kernel assigns one matrix element to each thread. A block covers 32 columns and 8 rows. Thread `(row, col)` reads `A[row * N + col]` and writes `B[col * N + row]`. Each thread owns one output element, so the threads can work independently. Neighboring threads read adjacent doubles and write to addresses `N` doubles apart. The grid rounds up in each dimension. A bounds check handles partial blocks, including the last row and column for `N = 1025`. [CUDA kernel](bonus/src/transpose_cuda.cu)

The benchmark uses the same seven sizes as Part 1. After one warm-up, CUDA events time ten kernel launches individually. Both host–device copies occur outside the timed region. After the last run, the CPU checks every output element. The log reports each kernel time and the effective bandwidth computed from the median. The ECE GPU run is pending. [CUDA event timing](https://docs.nvidia.com/cuda/cuda-c-best-practices-guide/index.html#using-cuda-gpu-timers)
