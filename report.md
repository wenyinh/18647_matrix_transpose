# HW5 — Matrix transpose

## Running it

I ran on `ece001` (12 Xeon cores and a Tesla T4) with GCC 8.5, OpenMP, single-threaded oneMKL 2026.2.2, Python 3.11 and CUDA 13.1. From the HW5 directory, I put the Python environment in temporary storage to save AFS space.

```bash
scratch=$(mktemp -d)
make setup VENV="$scratch/.venv"
source "$scratch/.venv/bin/activate"
make        # Parts 1–3
make bonus  # GPU
```

I checked each size and used the median of ten runs. Bandwidth counts one read and one write, including the indices and row offsets for CSR.

## Part 1 — Dense transpose

My two loops read rows and write columns. GCC loaded one double at a time at `-O1` and two at `-O3`, but still wrote them a row apart. At `N = 4096`, bandwidth barely changed (0.724 to 0.725 GB/s). oneMKL’s `mkl_domatcopy` reached 1.247 GB/s (1.72× `-O3`). [Plot](plots/plot-part1.pdf) · [Assembly](part1/results/part1-O3.s) · [oneMKL routine](https://www.intel.com/content/www/us/en/docs/onemkl/developer-reference-c/2024-1/mkl-omatcopy.html)

## Part 2 — CSR transpose

My matrix was about 1% full. For each output row, I scanned the input for entries with the matching column. GCC kept the row end in a register at `-O3`, but the repeated scans remained. At `N = 4096`, I got 0.00494 GB/s at `-O1`, 0.00602 at `-O3`, and 0.451 with oneMKL (75× `-O3`), including sorting and copying its output. [Plot](plots/plot-part2.pdf) · [Assembly](part2/results/part2-O3.s) · [oneMKL routine](https://www.intel.com/content/www/us/en/docs/onemkl/developer-reference-c/2026-2/mkl-sparse-convert-csr.html)

## Part 3 — Tiling, unrolling and OpenMP

Starting with the plain `-O3` loop, I tried one and two levels of square tiles that divided evenly. Then I tuned the inner-loop unroll factor (`U`, up to 16) and split the outer tile rows across OpenMP threads. The `static` schedule won at all seven sizes.

| N | One level (width, U) | Two levels (outer × inner, U) | Tile levels used by OpenMP | Threads |
|---:|---|---|---:|---:|
| 128 | 16, 15 | 32 × 16, 12 | 2 | 2 |
| 256 | 8, 7 | 16 × 8, 1 | 1 | 4 |
| 512 | 8, 7 | 128 × 8, 8 | 1 | 12 |
| 1024 | 8, 3 | 512 × 8, 2 | 1 | 12 |
| 1025 | 5, 1 | 205 × 5, 3 | 1 | 16 |
| 2048 | 8, 5 | 256 × 8, 6 | 2 | 8 |
| 4096 | 8, 7 | 256 × 8, 5 | 2 | 16 |

Before unrolling, two levels beat one at five of seven sizes. At `N = 4096`, the tuned two-level loop went from 2.24 GB/s serial to 8.59 GB/s with 16 threads (3.83×). At `N = 128`, serial was faster (7.52 vs. 5.37 GB/s). [Plot](plots/plot-part3.pdf) · [Tuning log](part3/results/part3-openmp-runs.log)

## Bonus — CUDA transpose

I used one thread per element in `32 × 8` blocks. Neighboring threads read adjacent doubles and write one output row apart. I used CUDA events to time just the kernel after a warm-up. All seven sizes passed, including the partial edge blocks at `N = 1025`. Bandwidth peaked at 105.33 GB/s for `N = 2048`. At `N = 4096`, I got 2.787 ms and 96.31 GB/s. [CUDA code](bonus/src/transpose_cuda.cu) · [GPU log](bonus/results/bonus-runs.log)
