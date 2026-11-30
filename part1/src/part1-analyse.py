from math import isfinite
from pathlib import Path
from statistics import median
from tempfile import TemporaryDirectory

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt

STYLES = {
    "part1": ("-O1", "#4978A5"),
    "part1-o3": ("-O3", "#BF592E"),
    "part1-accelerate": ("Apple Accelerate", "#317D63"),
}


def read_bandwidth(log_file):
    times = {program: {} for program in STYLES}
    for line in log_file.read_text().splitlines():
        if not line.strip():
            continue
        _, program, result = line.split("|", 2)
        size_text, status, time_text = result.split(", ")[:3]
        n = int(size_text.removeprefix("N = "))
        seconds = float(time_text.removeprefix("time = ").removesuffix(" s"))
        if program not in times or status != "transpose verified":
            raise ValueError(f"Unexpected benchmark result: {line}")
        if n <= 0 or seconds < 0 or not isfinite(seconds):
            raise ValueError(f"Invalid size or time: {line}")
        times[program].setdefault(n, []).append(seconds)

    sizes = sorted(times["part1"])
    bandwidth = {}
    for program, runs in times.items():
        if program == "part1-accelerate" and not runs:
            continue  # Older logs contain only the two compiler versions.
        if not sizes or sorted(runs) != sizes:
            raise ValueError(f"The log needs {program} runs for each matrix size.")
        bandwidth[program] = []
        for n in sizes:
            seconds = median(runs[n])
            if seconds == 0:
                raise ValueError(f"Median time is zero for {program}, N={n}.")
            bandwidth[program].append(16 * n * n / seconds / 1e9)
    return sizes, bandwidth


def main():
    results_dir = Path(__file__).resolve().parents[1] / "results"
    sizes, bandwidth = read_bandwidth(results_dir / "part1-compiler-runs.log")
    fig, ax = plt.subplots(figsize=(11.25, 6.5), layout="constrained")
    spacing = 0.80 / len(bandwidth)
    for index, (program, values) in enumerate(bandwidth.items()):
        label, color = STYLES[program]
        offset = (index - (len(bandwidth) - 1) / 2) * spacing
        positions = [i + offset for i in range(len(sizes))]
        bars = ax.bar(positions, values, width=0.9 * spacing, label=label, color=color)
        ax.bar_label(bars, fmt="%.2f", padding=3, fontsize=9)

    ax.set_title("Dense matrix transpose", loc="left", fontsize=17, fontweight="bold", pad=16)
    ax.set_xticks(range(len(sizes)), sizes)
    ax.set_xlabel("Matrix side length (N)")
    ax.set_ylabel("Effective bandwidth (GB/s, from median time)")
    ax.set_axisbelow(True)
    ax.grid(axis="y", color="#DFE5E9")
    ax.spines[["top", "right"]].set_visible(False)
    ax.margins(y=0.12)
    ax.legend(frameon=False, ncols=len(bandwidth), loc="upper center", bbox_to_anchor=(0.5, -0.14))

    o3 = bandwidth["part1-o3"][-1]
    method = "Both compiler runs transpose doubles with the same two nested loops."
    result = f"At N = {sizes[-1]}, -O3 delivers {o3 / bandwidth['part1'][-1]:.2f}x the -O1 bandwidth."
    if "part1-accelerate" in bandwidth:
        method += " The library version calls vDSP_mtransD."
        result += f" Accelerate delivers {bandwidth['part1-accelerate'][-1] / o3:.2f}x the -O3 bandwidth."
    fig.supxlabel(f"{method}\n{result}", x=0.015, ha="left", fontsize=9)

    output = results_dir.parents[1] / "plots/plot-part1.pdf"
    output.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=output.parent) as folder:
        pdf = Path(folder) / output.name
        fig.savefig(pdf)
        pdf.replace(output)
    plt.close(fig)


if __name__ == "__main__":
    main()
