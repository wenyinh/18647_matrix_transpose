import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[2]
SIZES = [128, 256, 512, 1024, 1025, 2048, 4096]
TRIALS = 10


def run_transpose(program, size):
    executable = ROOT / "build" / program
    return subprocess.check_output([executable, str(size)], text=True).strip()


def main():
    if sys.platform != "darwin":
        raise RuntimeError(f"Apple Accelerate requires macOS (Darwin). Detected {sys.platform}.")

    lines = []
    run_order = ["part1", "part1-o3", "part1-accelerate"]

    for size in SIZES:
        # Warm up each version once before recording results.
        for program in run_order:
            run_transpose(program, size)

        for trial in range(1, TRIALS + 1):
            for program in run_order:
                result = run_transpose(program, size)
                lines.append(f"{trial}|{program}|{result}\n")
            # Move the first version to the end for the next trial.
            first = run_order.pop(0)
            run_order.append(first)

    # Replace the log only after all results have been written.
    log_file = ROOT / "part1/results/part1-compiler-runs.log"
    log_file.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=log_file.parent) as folder:
        new_log = Path(folder) / log_file.name
        new_log.write_text("".join(lines), encoding="utf-8")
        new_log.replace(log_file)


if __name__ == "__main__":
    main()
