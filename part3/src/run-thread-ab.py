"""Measure OpenMP region overhead and memory placement for a fixed 4096-square transpose."""

import argparse
import csv
import math
import os
import platform
import random
import subprocess
import tempfile
from collections import defaultdict
from pathlib import Path
from statistics import median


ROOT = Path(__file__).resolve().parents[2]
CASES = (("A", "serial"), ("B", "serial"), ("B", "parallel"),
         ("copy", "serial"), ("copy", "parallel"), ("empty", "serial"))
FIELDS = ("run", "pair", "threads", "mode", "first_touch", "repeats", "seconds",
          "n", "host", "seed", "omp_places", "omp_proc_bind")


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


def measure(args):
    rng = random.Random(args.seed)
    counts = args.threads.copy()
    env = dict(os.environ, OMP_DYNAMIC="FALSE", OMP_SCHEDULE="static",
               OMP_PLACES="cores", OMP_PROC_BIND="spread")
    env.pop("OMP_WAIT_POLICY", None)
    env.pop("GOMP_SPINCOUNT", None)
    host = platform.node()
    rows = []
    orders = {}
    for pair in range(1, args.trials + 1):
        rng.shuffle(counts)
        for threads in counts:
            # A new random ordering and its reverse balance earlier/later slots.
            if pair % 2:
                orders[threads] = rng.sample(CASES, len(CASES))
            else:
                orders[threads].reverse()
            for mode, touch in orders[threads]:
                repeats = args.empty_repeats if mode == "empty" else args.repeats
                command = [str(args.binary), mode, str(threads), str(repeats), touch]
                output = subprocess.check_output(command, env=env, universal_newlines=True)
                values = output.split()
                if len(values) != 4 or values[:3] != command[1:4]:
                    raise ValueError("unexpected benchmark output: " + output)
                seconds = float(values[3])
                if not math.isfinite(seconds) or seconds <= 0:
                    raise ValueError("invalid elapsed time: " + output)
                rows.append((len(rows) + 1, pair, threads, mode, touch, repeats, values[3],
                             4096, host, args.seed, env["OMP_PLACES"], env["OMP_PROC_BIND"]))
        print("Finished round {}/{}.".format(pair, args.trials), flush=True)

    args.output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(mode="w", newline="", dir=str(args.output.parent),
                                     prefix=".abtest-", delete=False) as handle:
        temp = Path(handle.name)
        try:
            writer = csv.writer(handle, lineterminator="\n")
            writer.writerow(FIELDS)
            writer.writerows(rows)
            handle.close()
            os.replace(str(temp), str(args.output))
        finally:
            if temp.exists():
                temp.unlink()


def summarize(path):
    times = defaultdict(dict)
    with path.open(newline="") as handle:
        reader = csv.DictReader(handle)
        legacy = "first_touch" not in reader.fieldnames
        for row in reader:
            group = times[int(row["threads"]), int(row["pair"])]
            case = row["mode"], row.get("first_touch", "serial")
            if case in group:
                raise ValueError("duplicate measurement in run " + row["run"])
            group[case] = 1000 * float(row["seconds"]) / int(row["repeats"])

    required = set(CASES[:2] if legacy else CASES)
    if not times or any(set(group) != required for group in times.values()):
        raise ValueError("CSV has incomplete or unexpected cases")
    print("A re-enters each pass; B keeps one team. Times are medians per pass.")
    print("Serial/parallel describe array initialization. Positive paired gains mean faster.")
    headings = "threads    A ms    B ms   team gain %"
    if not legacy:
        headings += "    B(par) ms   touch gain %   empty us   copy GB/s (ser/par)"
    print(headings)
    for threads in sorted({t for t, p in times}):
        trials = [samples for (t, p), samples in times.items() if t == threads]
        typical = {case: median(sample[case] for sample in trials) for case in required}
        a, b = CASES[:2]
        team_gain = median(100 * (1 - r[b] / r[a]) for r in trials)
        line = f"{threads:7} {typical[a]:7.2f} {typical[b]:7.2f} {team_gain:13.2f}"
        if not legacy:
            placed, copy_serial, copy_parallel, empty = CASES[2:]
            touch_gain = median(100 * (1 - r[placed] / r[b]) for r in trials)
            mb_per_pass = 16 * 4096**2 / 1e6
            line += (f" {typical[placed]:12.2f} {touch_gain:14.2f}"
                     f" {typical[empty] * 1000:10.2f} {mb_per_pass / typical[copy_serial]:10.2f}"
                     f" / {mb_per_pass / typical[copy_parallel]:.2f}")
        print(line)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--output", type=Path, default=ROOT / "part3/results/abtest.csv")
    mode.add_argument("--summarize", type=Path, help="print the table from a completed run")
    parser.add_argument("--binary", type=Path, default=ROOT / "build/transpose-ab")
    parser.add_argument("--threads", type=thread_list, default=[1, 2, 4, 8, 12, 16])
    parser.add_argument("--trials", type=positive, default=6)
    parser.add_argument("--repeats", type=positive, default=24)
    parser.add_argument("--empty-repeats", type=positive, default=3000)
    parser.add_argument("--seed", type=int, default=647)
    args = parser.parse_args()
    if args.summarize:
        summarize(args.summarize)
    else:
        measure(args)
        summarize(args.output)
        print("Saved", args.output)


if __name__ == "__main__":
    main()
