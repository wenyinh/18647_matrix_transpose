# HW5 — Matrix transpose

## Running it

The whole assignment ran on `ece001` (12 Xeon cores and a Tesla T4) with GCC 8.5, OpenMP, single-threaded oneMKL 2026.2.2, Python 3.11 and CUDA 13.1. In an SSH session on `ece001`, open the HW5 directory and run `make setup` to create the Python environment.

```bash
make setup
make part1       # Parts 1
make part2       # Parts 2
make part3       # Parts 3
make abtest      # fixed-size OpenMP comparison (part3/results/abtest.csv)
make bonus       # bonus
```

## Part 1 — Dense transpose

The dense loop reads each input row in order and writes it down one output column. The benchmark compared this loop at `-O1` and `-O3` with oneMKL’s `mkl_domatcopy`. At each of the seven sizes, the run order rotated over ten trials. Each run timed one transpose after a warm-up, then checked the output. Bandwidth uses the median time and counts one 8-byte read and one 8-byte write per element.

At `-O1`, `movsd` moves one double at a time. The `-O3` loop loads two adjacent doubles with `movupd`, then stores them one row apart. That wider load made little difference at `N = 4096`, where the two builds reached 0.724 and 0.725 GB/s. oneMKL reached 1.247 GB/s, or 1.72× the `-O3` result.

## Part 2 — CSR transpose

The CSR baseline builds each output row by scanning the input rows for that column. The oneMKL timing includes the call to `mkl_sparse_convert_csr` with the transpose flag, sorting the result and copying it out. A fixed seed gave all three versions the same matrices, with about 1% nonzero entries. Timing followed Part 1. The byte count includes values, column indices and row offsets in both matrices.

The `-O1` inner loop reloads the row end from memory on each check. At `-O3`, GCC keeps it in `%edx` while skipping nonmatching entries. This saves loads, though the loop still scans every stored index for each output row. At `N = 4096`, bandwidth rose from 0.00494 GB/s at `-O1` to 0.00602 GB/s at `-O3`. oneMKL reached 0.451 GB/s, about 75× the `-O3` rate.

## Part 3 — Tiling, unrolling and OpenMP

Starting with the plain `-O3` loop, the tuning script tried one and two levels of square tiles for each `N`. The outer width had to divide `N`, and the inner width had to divide the outer width. With the best tile sizes fixed, the script tried inner-loop unroll factors (`U`) up to 16. It then tested thread counts and schedules for the OpenMP loop over the outer tile rows. The final comparison used median times from ten trials with shuffled run order.

Before unrolling, two tile levels beat one at five of seven sizes. The best OpenMP schedule was `static` at every size. At `N = 128`, the serial loop reached 7.52 GB/s and the two-thread version reached 5.37 GB/s. At `N = 4096`, the tuned two-level loop went from 2.24 GB/s in serial to 8.59 GB/s with 16 threads (3.83×).

| N | One level (width, U) | Two levels (outer × inner, U) | Tile levels used by OpenMP | Threads |
|---:|---|---|---:|---:|
| 128 | 16, 15 | 32 × 16, 12 | 2 | 2 |
| 256 | 8, 7 | 16 × 8, 1 | 1 | 4 |
| 512 | 8, 7 | 128 × 8, 8 | 1 | 12 |
| 1024 | 8, 3 | 512 × 8, 2 | 1 | 12 |
| 1025 | 5, 1 | 205 × 5, 3 | 1 | 16 |
| 2048 | 8, 5 | 256 × 8, 6 | 2 | 8 |
| 4096 | 8, 7 | 256 × 8, 5 | 2 | 16 |

## Bonus — CUDA transpose

Each thread in a `32 × 8` block transposes one double. Neighboring threads read adjacent values and write one output row apart. A bounds check handles blocks at the edges. After one warm-up, CUDA events timed ten kernel launches per size. Data transfers and the CPU check ran outside the timed interval.

All seven sizes passed, including `N = 1025`, where the edge blocks extend past the matrix. Bandwidth peaked at 105.33 GB/s for `N = 2048`. At `N = 4096`, the median kernel time was 2.787 ms (96.31 GB/s).
