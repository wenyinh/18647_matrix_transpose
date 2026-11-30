CXXFLAGS ?= -std=c++17 -Wall -Wextra
PYTHON ?= $(or $(wildcard .venv/bin/python3),python3)
N ?= 1024
BASELINE = part1/src/benchmark.cpp part1/src/transpose_baseline.cpp
ACCELERATE = part1/src/benchmark.cpp part1/src/transpose_accelerate.cpp
LOG = part1/results/part1-compiler-runs.log

.PHONY: all part1 part1-o3 part1-accelerate part1-asm part1-log part1-analyse clean
all: build/part1 build/part1-o3

# 1. Baseline (-O1)
part1: build/part1
	./$< "$(N)"
build/part1: $(BASELINE) part1/src/transpose.h Makefile | build
	$(CXX) $(CXXFLAGS) -O1 $(BASELINE) -o $@

# 2. Compiler optimization (-O3)
part1-o3: build/part1-o3
	./$< "$(N)"
build/part1-o3: $(BASELINE) part1/src/transpose.h Makefile | build
	$(CXX) $(CXXFLAGS) -O3 $(BASELINE) -o $@
part1-asm: part1/src/transpose_baseline.cpp part1/src/transpose.h | part1/results
	$(CXX) $(CXXFLAGS) -O1 -S $< -o part1/results/part1-O1.s
	$(CXX) $(CXXFLAGS) -O3 -S $< -o part1/results/part1-O3.s

# 3. Apple Accelerate
ifeq ($(shell uname -s),Darwin)
all: build/part1-accelerate
part1-accelerate: build/part1-accelerate
	./$< "$(N)"
build/part1-accelerate: $(ACCELERATE) part1/src/transpose.h Makefile | build
	$(CXX) $(CXXFLAGS) -O3 $(ACCELERATE) -o $@ -framework Accelerate

part1-log: $(LOG)
$(LOG):
	$(MAKE) build/part1 build/part1-o3 build/part1-accelerate
	$(PYTHON) part1/src/part1-log.py
else
.PHONY: build/part1-accelerate
part1-accelerate part1-log build/part1-accelerate $(LOG):
	$(error Apple Accelerate requires macOS (Darwin))
endif

part1-analyse: $(LOG)
	$(PYTHON) part1/src/part1-analyse.py

# Part 2: CSR matrix transpose
CSR_BASELINE = part2/src/benchmark.cpp part2/src/transpose_baseline.cpp
CSR_EIGEN = part2/src/benchmark.cpp part2/src/transpose_eigen.cpp
CSR_LOG = part2/results/part2-compiler-runs.log
CSR_BINS = build/part2 build/part2-o3 build/part2-eigen
EIGEN_CFLAGS ?= $(patsubst -I%,-isystem %,$(shell pkg-config --cflags eigen3))

.PHONY: part2 part2-o3 part2-eigen part2-asm part2-log part2-analyse
all: $(CSR_BINS)

# 1. Baseline (-O1)
part2: build/part2
	./$< "$(N)"
build/part2: $(CSR_BASELINE) part2/src/transpose.h Makefile | build
	$(CXX) $(CXXFLAGS) -O1 $(CSR_BASELINE) -o $@

# 2. Compiler optimization (-O3)
part2-o3: build/part2-o3
	./$< "$(N)"
build/part2-o3: $(CSR_BASELINE) part2/src/transpose.h Makefile | build
	$(CXX) $(CXXFLAGS) -O3 $(CSR_BASELINE) -o $@
part2-asm: part2/src/transpose_baseline.cpp part2/src/transpose.h | part2/results
	$(CXX) $(CXXFLAGS) -O1 -S $< -o part2/results/part2-O1.s
	$(CXX) $(CXXFLAGS) -O3 -S $< -o part2/results/part2-O3.s

# 3. Eigen Sparse
part2-eigen: build/part2-eigen
	./$< "$(N)"
build/part2-eigen: $(CSR_EIGEN) part2/src/transpose.h Makefile | build
	$(CXX) $(CXXFLAGS) -O3 $(EIGEN_CFLAGS) $(CSR_EIGEN) -o $@

part2-log: $(CSR_LOG)
$(CSR_LOG):
	$(MAKE) $(CSR_BINS)
	$(PYTHON) part2/src/part2-log.py
part2-analyse: $(CSR_LOG)
	$(PYTHON) part2/src/part2-analyse.py

build part1/results part2/results:
	mkdir -p $@
clean:
	rm -rf build part1/results part2/results
	$(RM) plots/part2.pdf
