"""Run or summarize paired fixed-size OpenMP transpose timings."""

import argparse
import csv
import math
import os
import platform
import random
import subprocess
from collections import defaultdict
from pathlib import Path
from statistics import median


ROOT = Path(__file__).resolve().parents[2]
FIELDS = (
    "run", "pair", "mode", "threads", "repeats", "seconds", "host",
    "seed", "omp_places", "omp_proc_bind", "omp_wait_policy",
)


def positive(value):
    number = int(value)
    if number < 1:
        raise argparse.ArgumentTypeError("expected a positive integer")
    return number


def thread_list(value):
    counts = [positive(item) for item in value.split(",")]
    if len(set(counts)) != len(counts):
        raise argparse.ArgumentTypeError("thread counts must be distinct")
    return counts


def timed_run(binary, mode, threads, repeats, env):
    command = [binary, mode, str(threads), str(repeats)]
    output = subprocess.check_output(command, text=True, env=env).strip()
    fields = output.split()
    if len(fields) != 4 or fields[:3] != command[1:]:
        raise ValueError(f"unexpected benchmark output: {output}")
    seconds = float(fields[3])
    if not math.isfinite(seconds) or seconds <= 0:
        raise ValueError(f"invalid elapsed time: {output}")
    return fields[3]


def measure(args):
    rng = random.Random(args.seed)
    counts = args.threads.copy()
    # At each thread count, alternate AB/BA across pairs. Randomize which starts.
    starts = {t: rng.randrange(2) for t in counts}
    env = dict(os.environ, OMP_SCHEDULE="static", OMP_DYNAMIC="FALSE")
    settings = (platform.node(), args.seed, env.get("OMP_PLACES", ""),
                env.get("OMP_PROC_BIND", ""), env.get("OMP_WAIT_POLICY", ""))
    binary = args.binary.resolve()
    if not binary.is_file():
        raise FileNotFoundError(f"benchmark not found: {binary}")
    with args.output.open("x", newline="") as handle:
        writer = csv.writer(handle)
        writer.writerow(FIELDS)
        run = 0
        for pair in range(1, args.trials + 1):
            rng.shuffle(counts)
            for threads in counts:
                order = ("AB", "BA")[(starts[threads] + pair - 1) % 2]
                for mode in order:
                    seconds = timed_run(binary, mode, threads, args.repeats, env)
                    run += 1
                    writer.writerow((run, pair, mode, threads, args.repeats, seconds, *settings))
                    handle.flush()
            print(f"Finished pair {pair}/{args.trials} at all thread counts.", flush=True)


def summarize(path):
    pairs = defaultdict(dict)
    with path.open(newline="") as handle:
        for row in csv.DictReader(handle):
            samples = pairs[int(row["threads"]), int(row["pair"])]
            mode = row["mode"]
            if mode not in ("A", "B") or mode in samples:
                raise ValueError(f"unexpected or duplicate mode in run {row['run']}")
            samples[mode] = 1000 * float(row["seconds"]) / int(row["repeats"])
    if not pairs or any(set(samples) != {"A", "B"} for samples in pairs.values()):
        raise ValueError("the file has missing A/B measurements")

    print("Times are milliseconds per transpose. A positive paired A-B favors B.")
    print("threads  pairs    A (ms)    B (ms)    A-B (ms)    B gain (%)    B faster")
    for threads in sorted({threads for threads, _ in pairs}):
        group = [samples for (t, _), samples in pairs.items() if t == threads]
        a = median(sample["A"] for sample in group)
        b = median(sample["B"] for sample in group)
        delta = median(sample["A"] - sample["B"] for sample in group)
        gain = median(100 * (1 - sample["B"] / sample["A"]) for sample in group)
        wins = sum(sample["B"] < sample["A"] for sample in group)
        print(f"{threads:7}  {len(group):5}  {a:8.3f}  {b:8.3f}  {delta:10.3f}"
              f"  {gain:12.2f}  {wins:4}/{len(group)}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--output", type=Path, help="new CSV for the raw timings")
    mode.add_argument("--summarize", type=Path, help="summarize an existing CSV")
    parser.add_argument("--binary", type=Path, default=ROOT / "build" / "transpose-ab")
    parser.add_argument("--threads", type=thread_list, default=[1, 2, 4, 8, 12, 16])
    parser.add_argument("--trials", type=positive, default=6, help="A/B pairs per thread count")
    parser.add_argument("--repeats", type=positive, default=100, help="transposes per timed batch")
    parser.add_argument("--seed", type=int, default=647)
    args = parser.parse_args()
    if args.output:
        measure(args)
    summarize(args.output or args.summarize)


if __name__ == "__main__":
    main()
