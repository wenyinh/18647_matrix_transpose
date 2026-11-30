import argparse
from math import isfinite
from pathlib import Path
from statistics import median
from tempfile import TemporaryDirectory

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt

METHODS = {
    "baseline": ("Sequential -O3", "#767F87"),
    "tile1": ("One-level tiles", "#8DB2D0"),
    "tile2": ("Two-level tiles", "#EDAB77"),
    "unroll1": ("One level + unroll", "#38668F"),
    "unroll2": ("Two levels + unroll", "#AA4E27"),
    "openmp": ("Tuned OpenMP", "#26765B"),
}


def effective_bandwidth(n, times):
    return 16 * n * n / median(times) / 1e9


def read_bandwidth(log_file):
    samples = {label: {} for label in ("Baseline", "One level", "Two levels")}
    for line in log_file.read_text().splitlines():
        if not line.startswith("compare|"):
            continue
        _, _, n, outer, inner, seconds = line.split("|")
        n, outer, inner = int(n), int(outer), int(inner)
        seconds = float(seconds)
        if n <= 0 or seconds <= 0 or not isfinite(seconds):
            raise ValueError(f"Invalid comparison run: {line}")
        label = "Baseline"
        if inner:
            label = "Two levels"
        elif outer:
            label = "One level"
        samples[label].setdefault(n, []).append(seconds)

    sizes = sorted(samples["Baseline"])
    bandwidth = {}
    for label, runs in samples.items():
        if not sizes or sorted(runs) != sizes:
            raise ValueError(f"The log needs {label} comparison runs for each size.")
        bandwidth[label] = [effective_bandwidth(n, runs[n]) for n in sizes]
    return sizes, bandwidth


def read_unroll_bandwidth(log_file):
    winners = {}
    samples = {}
    for line in log_file.read_text().splitlines():
        if line.startswith("# best N="):
            fields = dict(item.split("=") for item in line.split()[2:])
            n, outer, inner, u = (int(fields[k]) for k in ("N", "outer", "inner", "U"))
            level = "Two levels" if inner else "One level"
            if (n, level) in winners:
                raise ValueError(f"Duplicate selection: {line}")
            winners[n, level] = (outer, inner, u)
        elif line.startswith("compare|"):
            _, trial, n, outer, inner, u, seconds = line.split("|")
            key = (int(n), int(outer), int(inner), int(u))
            trial, seconds = int(trial), float(seconds)
            runs = samples.setdefault(key, {})
            if trial in runs or seconds <= 0 or not isfinite(seconds):
                raise ValueError(f"Invalid comparison run: {line}")
            runs[trial] = seconds

    sizes = sorted({n for n, level in winners})
    if not sizes:
        raise ValueError("No unroll factors were selected in this log.")
    series = {}
    for level in ("One level", "Two levels"):
        factors, original, selected = [], [], []
        for n in sizes:
            outer, inner, u = winners[n, level]
            control = samples.get((n, outer, inner, 1), {})
            tuned = samples.get((n, outer, inner, u), {})
            if not control or control.keys() != tuned.keys():
                raise ValueError(f"Missing comparison trials for {level}, N={n}.")
            factors.append(u)
            original.append(effective_bandwidth(n, control.values()))
            selected.append(effective_bandwidth(n, tuned.values()))
        series[level] = (factors, {"Original -O3": original, "Tuned -O3": selected})
    return sizes, series


def plot_openmp(log_file):
    selections = {}
    samples = {}
    for line in log_file.read_text().splitlines():
        if line.startswith("# series|"):
            _, n, method, *config = line.split("|")
            selected = selections.setdefault(int(n), {})
            if method in selected:
                raise ValueError(f"Duplicate series: {line}")
            selected[method] = tuple(config)
        elif line.startswith("compare|"):
            _, trial, n, *config, seconds = line.split("|")
            runs = samples.setdefault((int(n), tuple(config)), {})
            seconds = float(seconds)
            if trial in runs or seconds <= 0 or not isfinite(seconds):
                raise ValueError(f"Invalid comparison run: {line}")
            runs[trial] = seconds

    sizes = sorted(selections)
    if not sizes:
        raise ValueError("No final comparisons in the OpenMP log.")
    values = {method: [] for method in METHODS}
    for n in sizes:
        selected = selections[n]
        if selected.keys() != METHODS.keys():
            raise ValueError(f"Incomplete comparison for N={n}.")
        baseline = samples[n, selected["baseline"]]
        for method, config in selected.items():
            runs = samples.get((n, config), {})
            if not runs or runs.keys() != baseline.keys():
                raise ValueError(f"Missing comparison trials for {method}, N={n}.")
            values[method].append(effective_bandwidth(n, runs.values()))

    fig, ax = plt.subplots(figsize=(12.5, 6.6), layout="constrained")
    width = 0.85 / len(METHODS)
    for i, (method, (label, color)) in enumerate(METHODS.items()):
        offset = (i - (len(METHODS) - 1) / 2) * width
        bars = ax.bar([x + offset for x in range(len(sizes))], values[method],
                      width=width * 0.93, label=label, color=color)
        if method == "openmp":
            ax.bar_label(bars, fmt="%.1f", padding=3, fontsize=9)
    ticks = [f"{n}\nT={selections[n]['openmp'][3]}" for n in sizes]
    ax.set_xticks(range(len(sizes)), ticks)
    ax.set_title("Dense matrix transpose with automatic tuning", loc="left", fontsize=17, fontweight="bold", pad=16)
    ax.set_xlabel("Matrix side length (N) and selected OpenMP thread count (T)")
    ax.set_ylabel("Effective bandwidth (GB/s, from median time)")
    ax.set_axisbelow(True)
    ax.grid(axis="y", color="#DFE5E9")
    ax.spines[["top", "right"]].set_visible(False)
    ax.margins(y=0.12)
    ax.legend(frameon=False, ncols=3, loc="upper center", bbox_to_anchor=(0.5, -0.19))
    two_level_wins = sum(two > one for one, two in zip(values["tile1"], values["tile2"]))
    n = sizes[-1]
    inner = int(selections[n]["openmp"][1])
    matched_serial = "unroll2" if inner else "unroll1"
    speedup = values["openmp"][-1] / values[matched_serial][-1]
    fig.supxlabel(
        "The search varies tile sizes and inner-loop unrolling, then tests thread counts and schedules for the outer block rows.\n"
        f"Before unrolling, two levels beat one at {two_level_wins} of {len(sizes)} sizes. "
        f"At N = {n}, OpenMP delivers {speedup:.2f}x the bandwidth of the same serial configuration.",
        x=0.015, ha="left", fontsize=9,
    )
    return fig


def print_bandwidth(sizes, bandwidth, factors=None):
    columns = ["N", *bandwidth]
    if factors is not None:
        columns.append("Selected U")
    print("  ".join(f"{label:>14}" for label in columns))
    for i, n in enumerate(sizes):
        row = [str(n)] + [f"{values[i]:.2f}" for values in bandwidth.values()]
        if factors is not None:
            row.append(str(factors[i]))
        print("  ".join(f"{value:>14}" for value in row))


def main(stage="tiling"):
    results = Path(__file__).resolve().parents[1] / "results"
    log = results / f"part3-{stage}-runs.log"
    if stage == "tiling":
        print("Tiling bandwidth (GB/s)")
        print_bandwidth(*read_bandwidth(log))
        return
    if stage == "unroll":
        sizes, series = read_unroll_bandwidth(log)
        for level, (factors, bandwidth) in series.items():
            print(f"{level} of tiling, bandwidth (GB/s)")
            print_bandwidth(sizes, bandwidth, factors)
        return

    fig = plot_openmp(log)
    output = results.parents[1] / "plots/plot-part3.pdf"
    output.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=output.parent) as folder:
        pdf = Path(folder) / output.name
        fig.savefig(pdf)
        pdf.replace(output)
    plt.close(fig)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("stage", choices=["tiling", "unroll", "openmp"], nargs="?", default="tiling")
    main(parser.parse_args().stage)
