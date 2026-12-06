# Fixed-size OpenMP transpose on ece001

## Experiment

The question is whether repeatedly entering a parallel region accounts for the flattening of the transpose speedup. Both versions transpose a 4096 × 4096 row-major matrix of doubles into a separate output array. The input and output occupy 256 MiB in total. The versions call the same HW5 block-row kernel, with 256 × 256 outer tiles, 8 × 8 inner tiles, and an unroll factor of five. Static scheduling distributes the same 16 row bands in each pass.

A calls the original OpenMP parallel loop once per transpose. B opens one parallel region for a batch of 100 transposes and keeps the team inside that region. Both synchronize at the end of each pass. In both modes the program initializes the arrays, starts the OpenMP team, runs one warm-up transpose and clears the output before starting the clock. Each process checks every final element after stopping the clock. This isolates the effects of repeated parallel-region entry and exit with an already-warm team. Synchronization between passes remains in both versions.

The machine has two six-core Intel Xeon E5-2620 v3 sockets and 24 logical CPUs. The benchmark used GCC 8.5 with `-O3 -fopenmp`, static scheduling, core placement and close binding. Arrays were first touched by the main thread. Each of six rounds shuffled the order of thread counts with seed 647. At each count, A ran first in three rounds and B ran first in the other three. Each timed batch ran in a fresh process.

## Measurements

A and B times are medians in milliseconds per transpose. The paired change is the median of `100 × (A − B) / A` within each round. Positive values favor B. Speedups use each version's own one-thread median. Useful bandwidth counts 268,435,456 bytes per operation. The contiguous-copy reference uses the same array sizes, row-band assignments and persistent-team barriers, with contiguous reads and writes. Its bandwidth is the median of three batches of 30 copies at each thread count.

| Threads | A (ms) | B (ms) | A speedup | B speedup | Paired change | B faster | B (GB/s) | Copy (GB/s) |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 90.43 | 91.80 | 1.00× | 1.00× | -1.44% | 1/6 | 2.92 | 19.45 |
| 2 | 62.68 | 62.90 | 1.44× | 1.46× | -0.99% | 3/6 | 4.27 | 10.33 |
| 4 | 38.61 | 37.44 | 2.34× | 2.45× | +2.48% | 6/6 | 7.17 | 10.56 |
| 8 | 28.09 | 27.35 | 3.22× | 3.36× | +0.70% | 3/6 | 9.81 | 10.43 |
| 12 | 29.68 | 29.32 | 3.05× | 3.13× | +0.71% | 3/6 | 9.16 | 10.40 |
| 16 | 26.38 | 28.31 | 3.43× | 3.24× | -2.50% | 2/6 | 9.48 | 10.34 |

## Interpretation

A persistent team won all six pairs at four threads, with a median paired saving of 2.48%. At eight threads it won three of six pairs (+0.70%). At sixteen it won two of six (−2.50%). Moving from eight to sixteen threads reduced A from 28.09 to 26.38 ms, while B rose from 27.35 to 28.31 ms. Repeated parallel-region entry and exit therefore explain little of the high-thread plateau under these settings. Per-pass synchronization and work distribution are still present in B.

At 8, 12 and 16 threads, B delivered 9.81, 9.16 and 9.48 GB/s of useful transpose bandwidth. The corresponding contiguous-copy rates were 10.43, 10.40 and 10.34 GB/s. This is consistent with a data-movement limit under the tested placement. Copy reached 19.45 GB/s with one thread, so its high-thread plateau is a workload- and placement-specific reference. The machine has two NUMA nodes, the arrays were initialized by the main thread, and there are only 16 row bands. Those factors can also affect the comparison. Every requested memory-controller read/write event returned `<not supported>`. These measurements cannot establish saturation of the machine's physical DRAM channels.

## Reproduce

Run from the HW5 directory on ece001. Use a fresh output filename for each sweep.

```sh
make CXX=g++ build/transpose-ab
export OMP_PLACES=cores OMP_PROC_BIND=close OMP_SCHEDULE=static OMP_DYNAMIC=FALSE
unset OMP_WAIT_POLICY GOMP_SPINCOUNT
python3.11 part3/src/run-thread-ab.py --output /tmp/transpose-ab-new.csv --threads 1,2,4,8,12,16 --trials 6 --repeats 100 --seed 647
```

For the contiguous-copy reference, run `./build/transpose-ab copy THREADS 30` three times for each thread count, in ascending, descending, then ascending order. The executable prints the mode, actual team size, number of repetitions and total timed seconds. The raw records are in [A/B timings](transpose-ab-ece001.csv) and [copy timings](copy-reference.csv).
