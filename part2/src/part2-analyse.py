from math import isfinite
from pathlib import Path
from statistics import median
from tempfile import TemporaryDirectory

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt

STYLES = {
    "part2": ("-O1", "#4978A5"),
    "part2-o3": ("-O3", "#BF592E"),
    "part2-mkl": ("Intel oneMKL", "#317D63"),
}


def read_bandwidth(log_file):
    times = {program: {} for program in STYLES}
    payloads = {}
    for line in log_file.read_text().splitlines():
        if not line.strip():
            continue
        _, program, result = line.split("|", 2)
        fields = result.split(", ")
        size_text, status, time_text = fields[:3]
        if program not in times or status != "transpose verified":
            raise ValueError(f"Unexpected benchmark result: {line}")
        n = int(size_text.removeprefix("N = "))
        seconds = float(time_text.removeprefix("time = ").removesuffix(" s"))
        metadata = dict(field.split(" = ", 1) for field in fields[3:])
        nnz = int(metadata["nnz"])
        byte_count = int(metadata["bytes"])
        if n <= 0 or seconds < 0 or not isfinite(seconds):
            raise ValueError(f"Invalid size or time: {line}")
        if nnz < 0 or byte_count <= 0:
            raise ValueError(f"Invalid CSR payload: {line}")
        if n in payloads and payloads[n] != (nnz, byte_count):
            raise ValueError(f"Inconsistent input sizes for N={n}.")
        payloads[n] = (nnz, byte_count)
        times[program].setdefault(n, []).append(seconds)

    sizes = sorted(times["part2"])
    bandwidth = {}
    for program, runs in times.items():
        if not sizes or sorted(runs) != sizes:
            raise ValueError(f"The log needs {program} runs for each matrix size.")
        bandwidth[program] = []
        for n in sizes:
            seconds = median(runs[n])
            if seconds == 0:
                raise ValueError(f"Median time is zero for {program}, N={n}.")
            bandwidth[program].append(payloads[n][1] / seconds / 1e9)
    return sizes, bandwidth


def main():
    root = Path(__file__).resolve().parents[2]
    results = root / "part2/results"
    sizes, bandwidth = read_bandwidth(results / "part2-compiler-runs.log")
    fig, ax = plt.subplots(figsize=(11.25, 6.5), layout="constrained")
    spacing = 0.80 / len(bandwidth)
    for index, (program, values) in enumerate(bandwidth.items()):
        offset = (index - (len(bandwidth) - 1) / 2) * spacing
        positions = [i + offset for i in range(len(sizes))]
        label, color = STYLES[program]
        bars = ax.bar(positions, values, width=0.9 * spacing, label=label, color=color)
        if program == "part2":
            # Put the baseline label above both compiler bars so the two values stay legible.
            for x, value, o3 in zip(positions, values, bandwidth["part2-o3"]):
                ax.annotate(f"{value:.3g}", (x, max(value, o3)), xytext=(0, 14),
                            textcoords="offset points", ha="center", va="bottom", fontsize=8)
        else:
            ax.bar_label(bars, fmt="%.3g", padding=3, fontsize=8)

    ax.set_title("CSR matrix transpose", loc="left", fontsize=17, fontweight="bold", pad=16)
    ax.set_xticks(range(len(sizes)), sizes)
    ax.set_xlabel("Matrix side length (N)")
    ax.set_ylabel("Effective bandwidth (GB/s, log scale)")
    ax.set_axisbelow(True)
    ax.grid(axis="y", color="#DFE5E9")
    ax.spines[["top", "right"]].set_visible(False)
    values = [value for series in bandwidth.values() for value in series]
    ax.set_yscale("log")
    ax.set_ylim(min(values) / 2, max(values) * 2)
    ax.legend(frameon=False, ncols=len(bandwidth), loc="upper center", bbox_to_anchor=(0.5, -0.14))

    o3 = bandwidth["part2-o3"][-1]
    fig.supxlabel(
        "The baseline scans all CSR rows for each output row. Intel oneMKL transposes the CSR matrix and exports its values and indices.\n"
        f"At N = {sizes[-1]}, -O3 delivers {o3 / bandwidth['part2'][-1]:.2f}x the -O1 bandwidth. "
        f"oneMKL delivers {bandwidth['part2-mkl'][-1] / o3:.1f}x the -O3 bandwidth.",
        x=0.015, ha="left", fontsize=9,
    )

    output = root / "plots/plot-part2.pdf"
    output.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=output.parent) as folder:
        pdf = Path(folder) / output.name
        fig.savefig(pdf)
        pdf.replace(output)
    plt.close(fig)


if __name__ == "__main__":
    main()
