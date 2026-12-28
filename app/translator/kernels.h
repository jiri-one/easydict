#pragma once
#include <cstdint>

namespace ed {

// of the "base" models
constexpr int dim = 384, heads = 8;

using Dot = int (*)(const int8_t*, const int8_t*, int);
Dot selectDot();
int baseline(const int8_t* a, const int8_t* b, int n);
void quantize(const float* x, int8_t* a, int n, float multiplier);
void multiply(Dot dot, const int8_t* a, const int8_t* b, int rows, int inner, int cols,
              float scale, const float* bias, float* out, const uint16_t* ids = nullptr);
void normalize(float* x, const float* y, const float* weight, const float* bias, int rows);
void attention(const float* q, const float* k, const float* v, float* out, int rows, int count);
void recurrent(float* cell, float* x, const float* gate);

}
