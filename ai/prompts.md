# HW5 AI Prompts

1. Please read the HW5 instructions and explain what I need to measure and submit. Help me set up the C++ project with a simple Makefile.

2. I'd like to benchmark my dense transpose with `-O1` and `-O3` at the same values of `N`. Can you set up those runs and help me read the assembly to see what the compiler changed?

3. What does the shell script do? Can we run the benchmark with Python, keep the raw log, and have `part1-analyse.py` read it and plot the bandwidth? I'd like the grader to be able to run the scripts with `python3`.

4. On my Mac, I'd like the Apple Accelerate version in a separate C++ file. Can we time it at the same sizes and put it on one bandwidth plot with the `-O1` and `-O3` builds?

5. Could we reuse the Part 1 benchmark and plotting scripts for my CSR transpose? On second thought, let's keep the same measurements and give Part 2 its own scripts under `part2/` so each part can run on its own.

6. Why are we using Eigen for the CSR transpose? Which libraries does the assignment actually recommend?

7. For Part 3, I'd like to benchmark my tiled, unrolled, and OpenMP versions and keep the unrolled and OpenMP code in separate files. If the grader runs `make part3` from scratch, will it retest the tile sizes and unroll factors for each `N`?

8. Can we simplify the Makefile to one target per part that runs the whole experiment? Put the three bandwidth plots in `plots/` with the filenames from the assignment.

9. I want to move all the experiments from my Mac to `ece001`. Which of the libraries listed in the assignment can we use there for both dense and CSR transpose?

10. For the Intel oneMKL runs on `ece001`, can we add `make setup` to create the Python environment and have the run targets use the active Python? Please commit and sync the changes, rerun the experiments there, and copy the results back to my local project.

11. Where does the assignment mention compiler auto-parallelization? Is `-O3` enough for this comparison?

12. Can we time the CUDA transpose kernel I wrote for the bonus on `ece001` and copy its timing log back to my local project?
