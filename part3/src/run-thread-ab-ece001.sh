#!/bin/bash
set -euo pipefail
# Run on ece001 from any directory. Choose a new results directory for each sweep.
if [[ $# -ne 1 ]]; then
  echo "Usage: $0 NEW_RESULTS_DIRECTORY" >&2
  exit 2
fi
mkdir -- "$1"
out=$(cd -- "$1" && pwd)
cd -- "$(dirname -- "$0")/../.."
exec > >(tee "$out/run.log") 2>&1
export LC_ALL=C
export OMP_PLACES=cores OMP_PROC_BIND=close OMP_DYNAMIC=FALSE OMP_SCHEDULE=static
unset OMP_WAIT_POLICY GOMP_SPINCOUNT
py=python3
command -v python3.11 >/dev/null && py=python3.11
{
  hostname
  date -Is
  uname -srmo
  lscpu
  taskset -pc $$
  uptime
  g++ --version
  "$py" --version
  env | sort | grep '^OMP_'
  cat /proc/sys/kernel/perf_event_paranoid || true
  ls -d /sys/bus/event_source/devices/uncore_imc* 2>/dev/null || true
  command -v perf || true
  echo 'Fixed input N=4096, double, 256 x 256 outer, 8 x 8 inner, unroll=5. Both modes use 16 row bands. A runtime parallel for per pass. B one region per batch.'
  echo 'OpenMP wait policy and GNU spin count use the runtime defaults.'
  echo 'AB protocol: seed 647; 6 counterbalanced pairs, 100 transposes per process. Allocations, initialization, team warm-up, one transpose warm-up, output reset and full validation outside timer.'
} > "$out/environment.txt"
make -B CXX=g++ build/transpose-ab >"$out/build.log" 2>&1
set +e
if command -v perf >/dev/null; then
  pmu=$(find -L /sys/bus/event_source/devices -maxdepth 1 -name 'uncore_imc_[0-9]*' | sort | head -1)
  if test -n "$pmu" && test -e "$pmu/events/cas_count_read"; then
    name=$(basename "$pmu")
    perf stat -a -e "$name/cas_count_read/" -- true > "$out/counter-access.txt" 2>&1
    echo "IMC permissions check exit $?" >> "$out/counter-access.txt"
  else
    echo 'No standard Intel IMC CAS read perf event is exported on this host.' > "$out/counter-access.txt"
  fi
else
  echo 'perf executable unavailable.' > "$out/counter-access.txt"
fi
set -e
"$py" part3/src/run-thread-ab.py --output "$out/transpose-ab-ece001.csv" --threads 1,2,4,8,12,16 --trials 6 --repeats 100 | tee "$out/summary.txt"
printf 'trial,threads,repeats,total_seconds\n' > "$out/copy-reference.csv"
for trial in 1 2 3; do
   for t in $(if test "$trial" = 2; then echo 16 12 8 4 2 1; else echo 1 2 4 8 12 16; fi); do
     v=$(./build/transpose-ab copy "$t" 30)
     echo "$v" | awk -v trial="$trial" -v threads="$t" '$1=="copy" && $2==threads && $3==30 && $4>0 {print trial "," $2 "," $3 "," $4; ok=1} END{if (!ok) exit 1}' >> "$out/copy-reference.csv"
   done
done
if test -f "$out/counter-access.txt" && grep -q 'check exit 0' "$out/counter-access.txt"; then
 events=()
 for p in /sys/bus/event_source/devices/uncore_imc_[0-9]*; do
   if test -f "$p/events/cas_count_read" && test -f "$p/events/cas_count_write"; then
     name=$(basename "$p"); events+=(-e "$name/cas_count_read/" -e "$name/cas_count_write/")
   fi
 done
 if test "${#events[@]}" -gt 0; then
   for mode in A B copy; do
     for t in 8 12 16; do
       perf stat -a -x , "${events[@]}" -o "$out/perf-$mode-$t.csv" -- ./build/transpose-ab "$mode" "$t" 200 || true
     done
   done
 fi
fi
date -Is >> "$out/environment.txt"
uptime >> "$out/environment.txt"
echo "Results saved in $out"
