CXXFLAGS ?= -std=c++17 -Wall -Wextra
PYTHON ?= $(or $(wildcard .venv/bin/python3),python3)
PLATFORM := $(shell uname -s)

.PHONY: all part1 part2 part3 bonus clean
.NOTPARALLEL:
all: part1 part2 part3

# Part 1 - dense transpose: -O1, -O3, Apple Accelerate.
DENSE = part1/src
part1:
ifneq ($(PLATFORM),Darwin)
	$(error Apple Accelerate requires macOS (Darwin))
endif
	mkdir -p build part1/results
	$(CXX) $(CXXFLAGS) -O1 $(DENSE)/benchmark.cpp $(DENSE)/transpose_baseline.cpp -o build/part1
	$(CXX) $(CXXFLAGS) -O3 $(DENSE)/benchmark.cpp $(DENSE)/transpose_baseline.cpp -o build/part1-o3
	$(CXX) $(CXXFLAGS) -O3 $(DENSE)/benchmark.cpp $(DENSE)/transpose_accelerate.cpp -framework Accelerate -o build/part1-accelerate
	$(CXX) $(CXXFLAGS) -O1 -S $(DENSE)/transpose_baseline.cpp -o part1/results/part1-O1.s
	$(CXX) $(CXXFLAGS) -O3 -S $(DENSE)/transpose_baseline.cpp -o part1/results/part1-O3.s
	$(PYTHON) $(DENSE)/part1-log.py
	$(PYTHON) $(DENSE)/part1-analyse.py

# Part 2 - CSR transpose: -O1, -O3, Eigen.
CSR = part2/src
EIGEN_CFLAGS ?= $(patsubst -I%,-isystem %,$(shell pkg-config --cflags eigen3))
part2:
	mkdir -p build part2/results
	$(CXX) $(CXXFLAGS) -O1 $(CSR)/benchmark.cpp $(CSR)/transpose_baseline.cpp -o build/part2
	$(CXX) $(CXXFLAGS) -O3 $(CSR)/benchmark.cpp $(CSR)/transpose_baseline.cpp -o build/part2-o3
	$(CXX) $(CXXFLAGS) -O3 $(EIGEN_CFLAGS) $(CSR)/benchmark.cpp $(CSR)/transpose_eigen.cpp -o build/part2-eigen
	$(CXX) $(CXXFLAGS) -O1 -S $(CSR)/transpose_baseline.cpp -o part2/results/part2-O1.s
	$(CXX) $(CXXFLAGS) -O3 -S $(CSR)/transpose_baseline.cpp -o part2/results/part2-O3.s
	$(PYTHON) $(CSR)/part2-log.py
	$(PYTHON) $(CSR)/part2-analyse.py

# Part 3 - compile the baseline, then measure each tuning stage on this machine.
TUNING = part3/src
KERNEL = $(TUNING)/benchmark.cpp $(TUNING)/transpose_baseline.cpp $(TUNING)/transpose_unrolled.cpp
SERIAL = $(KERNEL) $(TUNING)/transpose_tiled.cpp
PARALLEL = $(KERNEL) $(TUNING)/transpose_openmp.cpp
part3: build/part3
	$(PYTHON) $(TUNING)/part3-tune.py tiling
	$(PYTHON) $(TUNING)/part3-tune.py unroll
	$(PYTHON) $(TUNING)/part3-tune.py openmp
	$(PYTHON) $(TUNING)/part3-analyse.py tiling
	$(PYTHON) $(TUNING)/part3-analyse.py unroll
	$(PYTHON) $(TUNING)/part3-analyse.py openmp

# The tuner requests these binaries for the unroll factors it tests.
ifeq ($(PLATFORM),Darwin)
LIBOMP ?= $(shell brew --prefix libomp)
OMP_FLAGS ?= -Xpreprocessor -fopenmp -I$(LIBOMP)/include -L$(LIBOMP)/lib -lomp
else
OMP_FLAGS ?= -fopenmp
endif
build/part3: $(SERIAL) $(TUNING)/transpose.h $(TUNING)/unroll_factor.h Makefile
	mkdir -p build
	$(CXX) $(CXXFLAGS) -O3 -I$(TUNING) $(SERIAL) -o $@

.PRECIOUS: build/part3-u%/unroll_factor.h
build/part3-u%/unroll_factor.h: Makefile
	mkdir -p $(@D)
	printf '%s\n' 'constexpr int unroll_factor = $*;' 'static_assert(unroll_factor > 0, "The unroll factor must be positive.");' > $@

build/part3-unroll-%: build/part3-u%/unroll_factor.h $(SERIAL) $(TUNING)/transpose.h Makefile
	$(CXX) $(CXXFLAGS) -O3 -Werror=unknown-pragmas -Ibuild/part3-u$* $(SERIAL) -o $@
build/part3-omp-%: build/part3-u%/unroll_factor.h $(PARALLEL) $(TUNING)/transpose.h Makefile
	$(CXX) $(CXXFLAGS) -O3 -Werror=unknown-pragmas -Ibuild/part3-u$* $(PARALLEL) $(OMP_FLAGS) -o $@

# Bonus - dense transpose on an NVIDIA GPU.
NVCC ?= $(or $(wildcard /usr/local/cuda/bin/nvcc),nvcc)
bonus:
	mkdir -p build bonus/results
	$(NVCC) -O3 -std=c++17 bonus/src/transpose_cuda.cu -o build/bonus
	./build/bonus > bonus/results/bonus-runs.log.tmp
	mv bonus/results/bonus-runs.log.tmp bonus/results/bonus-runs.log
	cat bonus/results/bonus-runs.log

clean:
	rm -rf build part1/results part2/results part3/results bonus/results
	$(RM) plots/plot-part1.pdf plots/plot-part2.pdf plots/plot-part3.pdf
