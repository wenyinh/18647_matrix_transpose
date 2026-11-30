#include <cuda_runtime.h>

#include <algorithm>
#include <cstddef>
#include <iomanip>
#include <iostream>
#include <stdexcept>
#include <vector>

using namespace std;

__global__ void transpose(const double* input, double* output, int n) {
    int col = blockIdx.x * blockDim.x + threadIdx.x;
    int row = blockIdx.y * blockDim.y + threadIdx.y;
    if (row < n && col < n) {
        output[size_t(col) * n + row] = input[size_t(row) * n + col];
    }
}

void check(cudaError_t status) {
    if (status != cudaSuccess) {
        throw runtime_error(cudaGetErrorString(status));
    }
}

void benchmark(int n) {
    size_t elements = size_t(n) * n;
    size_t bytes = elements * sizeof(double);
    vector<double> input(elements), output(elements);
    for (size_t i = 0; i < elements; i++) {
        input[i] = i + 1;
    }

    double* device_input;
    double* device_output;
    check(cudaMalloc(&device_input, bytes));
    check(cudaMalloc(&device_output, bytes));
    check(cudaMemcpy(device_input, input.data(), bytes, cudaMemcpyHostToDevice));
    check(cudaMemset(device_output, 0, bytes));

    dim3 block(32, 8);
    dim3 grid((n + block.x - 1) / block.x, (n + block.y - 1) / block.y);
    transpose<<<grid, block>>>(device_input, device_output, n);
    check(cudaGetLastError());
    check(cudaDeviceSynchronize());

    cudaEvent_t start, stop;
    check(cudaEventCreate(&start));
    check(cudaEventCreate(&stop));
    vector<float> times(10);
    for (size_t i = 0; i < times.size(); i++) {
        check(cudaEventRecord(start));
        transpose<<<grid, block>>>(device_input, device_output, n);
        check(cudaEventRecord(stop));
        check(cudaGetLastError());
        check(cudaEventSynchronize(stop));
        check(cudaEventElapsedTime(&times[i], start, stop));
        cout << "N = " << n << ", trial = " << i + 1 << ", kernel_ms = " << times[i] << '\n';
    }

    check(cudaMemcpy(output.data(), device_output, bytes, cudaMemcpyDeviceToHost));
    check(cudaEventDestroy(start));
    check(cudaEventDestroy(stop));
    check(cudaFree(device_input));
    check(cudaFree(device_output));

    for (int row = 0; row < n; row++) {
        for (int col = 0; col < n; col++) {
            if (output[size_t(row) * n + col] != input[size_t(col) * n + row]) {
                cerr << "N = " << n << ", incorrect transpose at (" << row << ", " << col << ")\n";
                throw runtime_error("GPU output failed verification.");
            }
        }
    }

    sort(times.begin(), times.end());
    double median_ms = (times[4] + times[5]) / 2.0;
    double bandwidth = 2.0 * bytes / (median_ms * 1e6);
    cout << "N = " << n << ", transpose verified, median_ms = " << median_ms
         << ", bandwidth = " << bandwidth << " GB/s\n";
}

int main() {
    try {
        cudaDeviceProp gpu;
        check(cudaGetDeviceProperties(&gpu, 0));
        cout << "GPU = " << gpu.name << ", compute capability = " << gpu.major << '.' << gpu.minor << '\n';
        cout << fixed << setprecision(6);
        for (int n : {128, 256, 512, 1024, 1025, 2048, 4096}) {
            benchmark(n);
        }
    } catch (const exception& error) {
        cerr << error.what() << '\n';
        return 1;
    }
}
