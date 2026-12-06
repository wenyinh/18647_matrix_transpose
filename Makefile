CXXFLAGS ?= -std=c++17 -Wall -Wextra
PYTHON ?= python3
VENV ?= .venv
SETUP_PYTHON = $(shell $(PYTHON) -c 'import sys; print(sys.executable if sys.version_info >= (3, 9) else "python3.11")')
MKLROOT ?= $(firstword $(wildcard /opt/intel/oneapi/mkl/latest /opt/intel/mkl))
MKL_PREFIX = $(or $(MKLROOT),$(shell $(PYTHON) -c 'import sys; print(sys.prefix)'))
MKL_LIB = $(if $(wildcard $(MKL_PREFIX)/lib/intel64),$(MKL_PREFIX)/lib/intel64,$(MKL_PREFIX)/lib)
MKL_LIBS = $(foreach name,intel_lp64 sequential core,$(firstword $(wildcard $(MKL_LIB)/libmkl_$(name).so*)))
MKL_FLAGS = -I$(MKL_PREFIX)/include -Wl,-rpath,$(MKL_LIB) -Wl,--no-as-needed $(MKL_LIBS) -lpthread -lm -ldl

.PHONY: all setup part1 part2 part3 abtest bonus clean
.NOTPARALLEL:
all: part1 part2 part3

setup:
	"$(SETUP_PYTHON)" -m venv "$(VENV)"
	"$(VENV)/bin/python" -m pip install --no-cache-dir -r requirements.txt
ifeq ($(shell uname -sm),Linux x86_64)
ifeq ($(wildcard $(addsuffix /include/mkl.h,$(MKLROOT))),)
	"$(VENV)/bin/python" -m pip install --no-cache-dir mkl-devel
endif
endif

# Part 1 - dense transpose: -O1, -O3, Intel oneMKL.
DENSE = part1/src
part1:
	mkdir -p build part1/results
	$(CXX) $(CXXFLAGS) -O1 $(DENSE)/benchmark.cpp $(DENSE)/transpose_baseline.cpp -o build/part1
	$(CXX) $(CXXFLAGS) -O3 $(DENSE)/benchmark.cpp $(DENSE)/transpose_baseline.cpp -o build/part1-o3
	$(CXX) $(CXXFLAGS) -O3 $(DENSE)/benchmark.cpp $(DENSE)/transpose_mkl.cpp $(MKL_FLAGS) -o build/part1-mkl
	$(CXX) $(CXXFLAGS) -O1 -S $(DENSE)/transpose_baseline.cpp -o part1/results/part1-O1.s
	$(CXX) $(CXXFLAGS) -O3 -S $(DENSE)/transpose_baseline.cpp -o part1/results/part1-O3.s
	$(PYTHON) $(DENSE)/part1-log.py
	$(PYTHON) $(DENSE)/part1-analyse.py

# Part 2 - CSR transpose: -O1, -O3, Intel oneMKL.
CSR = part2/src
part2:
	mkdir -p build part2/results
	$(CXX) $(CXXFLAGS) -O1 $(CSR)/benchmark.cpp $(CSR)/transpose_baseline.cpp -o build/part2
	$(CXX) $(CXXFLAGS) -O3 $(CSR)/benchmark.cpp $(CSR)/transpose_baseline.cpp -o build/part2-o3
	$(CXX) $(CXXFLAGS) -O3 $(CSR)/benchmark.cpp $(CSR)/transpose_mkl.cpp $(MKL_FLAGS) -o build/part2-mkl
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
OMP_FLAGS ?= -fopenmp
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

# Fixed-size comparison of repeated and persistent OpenMP parallel regions.
AB_SOURCES = $(TUNING)/transpose-ab.cpp $(TUNING)/transpose_openmp.cpp $(TUNING)/transpose_unrolled.cpp
# On macOS the system compiler uses the separately installed OpenMP runtime.
AB_OMP_FLAGS = $(OMP_FLAGS)
ifeq ($(shell uname -s),Darwin)
ifeq ($(origin CXX),default)
AB_LIBOMP ?= $(firstword $(wildcard /opt/homebrew/opt/libomp /usr/local/opt/libomp))
ifneq ($(AB_LIBOMP),)
AB_OMP_FLAGS = -Xpreprocessor -fopenmp -I$(AB_LIBOMP)/include -L$(AB_LIBOMP)/lib -lomp
endif
endif
endif
abtest: build/transpose-ab
	$(PYTHON) $(TUNING)/run-thread-ab.py

build/transpose-ab: $(AB_SOURCES) build/part3-u5/unroll_factor.h $(TUNING)/transpose.h Makefile
	$(CXX) $(CXXFLAGS) -O3 -Werror=unknown-pragmas -Ibuild/part3-u5 $(AB_SOURCES) $(AB_OMP_FLAGS) -o $@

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
