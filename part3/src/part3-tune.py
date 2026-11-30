import argparse
import os
import random
import subprocess
from math import isfinite
from pathlib import Path
from statistics import median
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[2]
SIZES = [128, 256, 512, 1024, 1025, 2048, 4096]
SEARCH_TRIALS = 3
COMPARE_TRIALS = 10
MAX_UNROLL = 16
UNROLL_SEARCH_TRIALS = 5


def measure(n, outer, inner, factor=1, threads=0, schedule="serial"):
    program = "part3" if factor == 1 else f"part3-unroll-{factor}"
    env = None
    if threads:
        program = f"part3-omp-{factor}"
        env = dict(os.environ, OMP_NUM_THREADS=str(threads), OMP_SCHEDULE=schedule)
    command = [ROOT / "build" / program, str(n)]
    if outer:
        command.append(str(outer))
    if inner:
        command.append(str(inner))
    result = subprocess.check_output(command, text=True, env=env).strip()
    fields = result.split(", ")
    if fields[:2] != [f"N = {n}", "transpose verified"]:
        raise ValueError(f"Unexpected result: {result}")
    if (factor > 1 or threads) and f"unroll = {factor}" not in fields:
        raise ValueError(f"Unexpected unroll factor: {result}")
    if threads and f"threads = {threads}" not in fields:
        raise ValueError(f"Unexpected OpenMP team size: {result}")
    seconds = float(fields[2].removeprefix("time = ").removesuffix(" s"))
    if seconds <= 0 or not isfinite(seconds):
        raise ValueError(f"Invalid timing: {result}")
    return seconds


def measure_rounds(log, phase, n, configs, trials, rng):
    times = {config: [] for config in configs}
    order = list(configs)
    for trial in range(1, trials + 1):
        rng.shuffle(order)
        for config in order:
            seconds = measure(n, *config)
            times[config].append(seconds)
            parameters = "|".join(str(value) for value in config)
            log.write(f"{phase}|{trial}|{n}|{parameters}|{seconds}\n")
    return times


def tune(log, n, rng):
    # Skip width 1 and the full matrix when searching for a useful tile size.
    divisors = [b for b in range(2, n) if n % b == 0]
    one_level = [(b, 0) for b in divisors]
    two_levels = []
    for outer in divisors:
        for inner in divisors:
            if inner < outer and outer % inner == 0:
                two_levels.append((outer, inner))

    measure(n, 0, 0)  # Warm up before the search.
    times = measure_rounds(log, "search", n, one_level + two_levels, SEARCH_TRIALS, rng)
    best_one = min(one_level, key=lambda config: median(times[config]))
    best_two = min(two_levels, key=lambda config: median(times[config]))
    summary = f"best N={n} single={best_one[0]} outer={best_two[0]} inner={best_two[1]}"
    log.write(f"# {summary}\n")
    print(summary, flush=True)

    finalists = [(0, 0), best_one, best_two]
    for outer, inner in finalists:
        measure(n, outer, inner)
    measure_rounds(log, "compare", n, finalists, COMPARE_TRIALS, rng)


def read_tiling_winners(path):
    tiles = {}
    for line in path.read_text().splitlines():
        if not line.startswith("# best N="):
            continue
        fields = dict(item.split("=") for item in line.split()[2:])
        n = int(fields["N"])
        single, outer, inner = int(fields["single"]), int(fields["outer"]), int(fields["inner"])
        if n in tiles or min(n, single, outer, inner) <= 0 or n % single or n % outer or outer % inner:
            raise ValueError(f"Invalid saved tiles: {line}")
        tiles[n] = [(single, 0), (outer, inner)]
    if not tiles:
        raise ValueError(f"No winning tile sizes in {path}")
    return tiles


def unroll_factors(outer, inner):
    width = inner or outer
    return range(1, min(width, MAX_UNROLL) + 1)


def tune_unroll(log, n, tiles, rng):
    configs = []
    for outer, inner in tiles:
        for factor in unroll_factors(outer, inner):
            configs.append((outer, inner, factor))
            measure(n, outer, inner, factor)  # Warm each candidate before recording.
    times = measure_rounds(log, "search", n, configs, UNROLL_SEARCH_TRIALS, rng)

    finalists = []
    for outer, inner in tiles:
        factors = unroll_factors(outer, inner)
        best = min(factors, key=lambda u: median(times[outer, inner, u]))
        summary = f"best N={n} outer={outer} inner={inner} U={best}"
        log.write(f"# {summary}\n")
        print(summary, flush=True)
        finalists.append((outer, inner, 1))
        if best != 1:
            finalists.append((outer, inner, best))

    for config in finalists:
        measure(n, *config)
    measure_rounds(log, "compare", n, finalists, COMPARE_TRIALS, rng)


def read_unroll_winners(path):
    tiles = {}
    for line in path.read_text().splitlines():
        if line.startswith("# best N="):
            fields = dict(item.split("=") for item in line.split()[2:])
            n, outer, inner, u = (int(fields[k]) for k in ("N", "outer", "inner", "U"))
            if min(n, outer, u) < 1 or inner < 0 or n % outer or (inner and outer % inner):
                raise ValueError(f"Invalid unroll selection: {line}")
            tiles.setdefault(n, []).append((outer, inner, u))
    if not tiles:
        raise ValueError(f"No unroll selections in {path}")
    for n, pair in tiles.items():
        pair.sort(key=lambda config: config[1])
        if len(pair) != 2 or pair[0][1] != 0 or pair[1][1] == 0:
            raise ValueError(f"Expected one single-level and one two-level selection for N={n}.")
    return tiles


def thread_counts(tile_rows):
    cpus = len(os.sched_getaffinity(0)) if hasattr(os, "sched_getaffinity") else os.cpu_count() or 1
    limit = min(tile_rows, cpus, int(os.environ.get("OMP_THREAD_LIMIT", cpus)))
    counts = {1, (limit + 1) // 2, limit}
    count = 2
    while count <= limit:
        counts.add(count)
        count *= 2
    return sorted(counts)


def tune_openmp(log, n, tiles, rng):
    configs = []
    for outer, inner, u in tiles:
        for threads in thread_counts(n // outer):
            schedules = ["static"] if threads == 1 else ["static", "static,1"]
            for schedule in schedules:
                config = (outer, inner, u, threads, schedule)
                configs.append(config)
                measure(n, *config)
    times = measure_rounds(log, "search", n, configs, SEARCH_TRIALS, rng)
    best = min(configs, key=lambda config: median(times[config]))
    outer, inner, u, threads, schedule = best
    summary = f"best N={n} outer={outer} inner={inner} U={u} threads={threads} schedule={schedule}"
    log.write(f"# {summary}\n")
    print(summary, flush=True)

    # Re-measure every plotted approach together. U=1 can make two series identical.
    one, two = tiles
    approaches = {
        "baseline": (0, 0, 1, 0, "serial"),
        "tile1": (one[0], 0, 1, 0, "serial"),
        "tile2": (two[0], two[1], 1, 0, "serial"),
        "unroll1": (*one, 0, "serial"),
        "unroll2": (*two, 0, "serial"),
        "openmp": best,
    }
    for method, config in approaches.items():
        parameters = "|".join(str(value) for value in config)
        log.write(f"# series|{n}|{method}|{parameters}\n")
    finalists = list(dict.fromkeys(approaches.values()))
    for config in finalists:
        measure(n, *config)
    measure_rounds(log, "compare", n, finalists, COMPARE_TRIALS, rng)


def main(stage="tiling"):
    results = ROOT / "part3/results"
    log_file = results / f"part3-{stage}-runs.log"
    if stage == "unroll":
        tiles = read_tiling_winners(results / "part3-tiling-runs.log")
        widths = [inner or outer for choices in tiles.values() for outer, inner in choices]
        programs = ["build/part3"]
        for u in range(2, min(MAX_UNROLL, max(widths)) + 1):
            programs.append(f"build/part3-unroll-{u}")
    elif stage == "openmp":
        tiles = read_unroll_winners(results / "part3-unroll-runs.log")
        factors = sorted({u for pair in tiles.values() for outer, inner, u in pair})
        programs = ["build/part3"]
        programs.extend(f"build/part3-unroll-{u}" for u in factors if u > 1)
        programs.extend(f"build/part3-omp-{u}" for u in factors)
    if stage != "tiling":
        subprocess.run(["make", *programs], cwd=ROOT, check=True)
    log_file.parent.mkdir(parents=True, exist_ok=True)
    rng = random.Random(647)
    with TemporaryDirectory(dir=log_file.parent) as folder:
        new_log = Path(folder) / log_file.name
        with new_log.open("w", encoding="utf-8") as log:
            if stage == "openmp":
                log.write("# phase|trial|N|outer|inner|U|threads|schedule|seconds (threads=0 means serial)\n")
                for n, pair in sorted(tiles.items()):
                    tune_openmp(log, n, pair, rng)
            elif stage == "unroll":
                log.write("# phase|trial|N|outer|inner|U|seconds (U=1 uses the original -O3 loop)\n")
                for n, pair in sorted(tiles.items()):
                    tune_unroll(log, n, pair, rng)
            else:
                log.write("# phase|trial|N|outer|inner|seconds (0 means no tile at that level)\n")
                for n in SIZES:
                    tune(log, n, rng)
        new_log.replace(log_file)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("stage", choices=["tiling", "unroll", "openmp"], nargs="?", default="tiling")
    main(parser.parse_args().stage)
