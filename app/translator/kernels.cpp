#include "kernels.h"
#include "tokenizer.h"
#include <algorithm>
#include <cmath>

#if defined(__x86_64__) || defined(_M_X64)
#include <immintrin.h>
#ifdef _MSC_VER
#include <intrin.h>
#endif
#elif defined(__ARM_NEON) || defined(__aarch64__)
#include <arm_neon.h>
#if defined(__aarch64__) && defined(__linux__)
#include <sys/auxv.h>
#include <asm/hwcap.h>
#endif
#endif

namespace ed {

#if defined(__x86_64__) || defined(_M_X64)

static int sum(__m128i x) {
  x = _mm_add_epi32(x, _mm_srli_si128(x, 8));
  return _mm_cvtsi128_si32(_mm_add_epi32(x, _mm_srli_si128(x, 4)));
}

int baseline(const int8_t* a, const int8_t* b, int n) {
  __m128i s = _mm_setzero_si128();
  for (int i = 0; i < n; i += 16) {
    auto x = _mm_loadu_si128(reinterpret_cast<const __m128i*>(a + i));
    auto y = _mm_loadu_si128(reinterpret_cast<const __m128i*>(b + i));
    auto u = _mm_srai_epi16(_mm_unpacklo_epi8(x, x), 8);
    auto v = _mm_srai_epi16(_mm_unpacklo_epi8(y, y), 8);
    s = _mm_add_epi32(s, _mm_madd_epi16(u, v));
    u = _mm_srai_epi16(_mm_unpackhi_epi8(x, x), 8);
    v = _mm_srai_epi16(_mm_unpackhi_epi8(y, y), 8);
    s = _mm_add_epi32(s, _mm_madd_epi16(u, v));
  }
  return sum(s);
}

#if defined(__GNUC__) || defined(__clang__)
__attribute__((target("avx2")))
#endif
static int avx2(const int8_t* a, const int8_t* b, int n) {
  __m256i s = _mm256_setzero_si256();
  for (int i = 0; i < n; i += 32) {
    auto x = _mm256_loadu_si256(reinterpret_cast<const __m256i*>(a + i));
    auto y = _mm256_loadu_si256(reinterpret_cast<const __m256i*>(b + i));
    // With activations in [-127,127] even two products with -128 fit in a short.
    auto pairs = _mm256_maddubs_epi16(_mm256_abs_epi8(y), _mm256_sign_epi8(x, y));
    s = _mm256_add_epi32(s, _mm256_madd_epi16(pairs, _mm256_set1_epi16(1)));
  }
  return sum(_mm_add_epi32(_mm256_castsi256_si128(s), _mm256_extracti128_si256(s, 1)));
}

Dot selectDot() {
#ifdef _MSC_VER
  int regs[4];
  __cpuid(regs, 1);
  if ((regs[2] & 0x18000000) != 0x18000000 || (_xgetbv(0) & 6) != 6) return baseline;
  __cpuidex(regs, 7, 0);
  return regs[1] & 32 ? avx2 : baseline;
#else
  return __builtin_cpu_supports("avx2") ? avx2 : baseline;
#endif
}

#elif defined(__ARM_NEON) || defined(__aarch64__)

static int32x4_t addProducts(int32x4_t sum, int8x16_t x, int8x16_t y) {
  auto p = vmull_s8(vget_low_s8(x), vget_low_s8(y));
  return vpadalq_s16(sum, vmlal_s8(p, vget_high_s8(x), vget_high_s8(y)));
}

static int sum(int32x4_t x) {
  auto pair = vadd_s32(vget_low_s32(x), vget_high_s32(x));
  return vget_lane_s32(vpadd_s32(pair, pair), 0);
}

int baseline(const int8_t* a, const int8_t* b, int n) {
  int32x4_t acc[4] = {};
  int i = 0;
  for (; i + 64 <= n; i += 64) {
    // The decoder streams weights faster than the A53 hardware prefetcher can follow.
    __builtin_prefetch(reinterpret_cast<const void*>(uintptr_t(b + i) + 512));
    for (int j = 0; j < 4; ++j)
      acc[j] = addProducts(acc[j], vld1q_s8(a + i + j * 16), vld1q_s8(b + i + j * 16));
  }
  for (; i < n; i += 16) acc[0] = addProducts(acc[0], vld1q_s8(a + i), vld1q_s8(b + i));
  return sum(vaddq_s32(vaddq_s32(acc[0], acc[1]), vaddq_s32(acc[2], acc[3])));
}

static void fourRows(const int8_t* a, const int8_t* b, int inner, int cols, float scale,
                     const float* bias, float* out) {
  for (int j = 0; j < cols; j += 2) {
    int32x4_t acc[4][2] = {};
    for (int k = 0; k < inner; k += 16) {
      auto y = vld1q_s8(b + j * inner + k);
      auto z = vld1q_s8(b + (j + 1) * inner + k);
      for (int i = 0; i < 4; ++i) {
        auto x = vld1q_s8(a + i * inner + k);
        acc[i][0] = addProducts(acc[i][0], x, y);
        acc[i][1] = addProducts(acc[i][1], x, z);
      }
    }
    for (int i = 0; i < 4; ++i) {
      for (int t = 0; t < 2; ++t)
        out[i * cols + j + t] = sum(acc[i][t]) * scale + (bias ? bias[j + t] : 0);
    }
  }
}

#if defined(__aarch64__) && (defined(__linux__) || defined(__APPLE__))
__attribute__((target("+dotprod")))
static int dotprod(const int8_t* a, const int8_t* b, int n) {
  int32x4_t acc[4] = {};
  for (int i = 0; i < n; i += 16) {
    int j = (i / 16) % 4;
    acc[j] = vdotq_s32(acc[j], vld1q_s8(a + i), vld1q_s8(b + i));
  }
  return vaddvq_s32(vaddq_s32(vaddq_s32(acc[0], acc[1]), vaddq_s32(acc[2], acc[3])));
}
#endif

Dot selectDot() {
#if defined(__aarch64__) && defined(__APPLE__)
  return dotprod;
#elif defined(__aarch64__) && defined(__linux__) && defined(HWCAP_ASIMDDP)
  if (getauxval(AT_HWCAP) & HWCAP_ASIMDDP) return dotprod;
#endif
  return baseline;
}

#else

int baseline(const int8_t* a, const int8_t* b, int n) {
  int sum = 0;
  for (int i = 0; i < n; ++i) sum += a[i] * b[i];
  return sum;
}

Dot selectDot() { return baseline; }

#endif

void quantize(const float* x, int8_t* a, int n, float multiplier) {
  int i = 0;
#if defined(__aarch64__)
  for (; i + 16 <= n; i += 16) {
    int16x4_t v[4];
    for (int j = 0; j < 4; ++j)
      v[j] = vqmovn_s32(vcvtnq_s32_f32(vmulq_n_f32(vld1q_f32(x + i + 4 * j), multiplier)));
    auto lo = vqmovn_s16(vcombine_s16(v[0], v[1]));
    auto hi = vqmovn_s16(vcombine_s16(v[2], v[3]));
    vst1q_s8(a + i, vmaxq_s8(vcombine_s8(lo, hi), vdupq_n_s8(-127)));
  }
#elif defined(__x86_64__) || defined(_M_X64)
  for (; i + 16 <= n; i += 16) {
    __m128i v[4];
    for (int j = 0; j < 4; ++j) {
      auto z = _mm_mul_ps(_mm_loadu_ps(x + i + 4 * j), _mm_set1_ps(multiplier));
      v[j] = _mm_cvtps_epi32(_mm_min_ps(_mm_set1_ps(127), _mm_max_ps(_mm_set1_ps(-127), z)));
    }
    auto packed = _mm_packs_epi16(_mm_packs_epi32(v[0], v[1]), _mm_packs_epi32(v[2], v[3]));
    _mm_storeu_si128(reinterpret_cast<__m128i*>(a + i), packed);
  }
#endif
  for (; i < n; ++i) {
    float z = std::max(-127.f, std::min(127.f, x[i] * multiplier));
    a[i] = int8_t(std::nearbyint(z));
  }
}

void multiply(Dot dot, const int8_t* a, const int8_t* b, int rows, int inner, int cols,
              float scale, const float* bias, float* out, const uint16_t* ids) {
  int i = 0;
#if defined(__ARM_NEON) || defined(__aarch64__)
  if (dot == baseline && !ids && cols % 2 == 0) {
    for (; i + 4 <= rows; i += 4)
      fourRows(a + i * inner, b, inner, cols, scale, bias, out + i * cols);
  }
#endif
  for (; i < rows; ++i) {
    for (int j = 0; j < cols; ++j) {
      int id = ids ? ids[j] : j;
      out[i * cols + j] = dot(a + i * inner, b + id * inner, inner) * scale + (bias ? bias[id] : 0);
    }
  }
}

// Keep Marian's 32-way sum order to avoid crossing rounding boundaries.
static float sum32(float* x) {
  for (int j = 0; j < 8; ++j) x[j] = (x[j] + x[j + 8]) + (x[j + 16] + x[j + 24]);
  for (int step = 4; step; step /= 2)
    for (int j = 0; j < step; ++j) x[j] += x[j + step];
  return x[0];
}

void normalize(float* x, const float* y, const float* weight, const float* bias, int rows) {
  float scale = 1.f / dim;
  for (int i = 0; i < rows; ++i, x += dim, y += dim) {
    float sums[32] = {}, squares[32] = {};
    for (int j = 0; j < dim; ++j) {
      x[j] += y[j];
      sums[j % 32] += x[j];
    }
    float mean = sum32(sums) * scale;
    for (int j = 0; j < dim; ++j) {
      float d = x[j] - mean;
      squares[j % 32] = std::fma(d, d, squares[j % 32]);
    }
    float inv = 1.f / std::sqrt(std::fma(sum32(squares), scale, 1e-6f));
    for (int j = 0; j < dim; ++j) x[j] = std::fma(weight[j] * (x[j] - mean), inv, bias[j]);
  }
}

void attention(const float* q, const float* k, const float* v, float* out, int rows, int count) {
  constexpr int width = dim / heads;
  int lanes = count % 8 == 0 ? 8 : count % 4 == 0 ? 4 : 1;
  float scale = 1.f / std::sqrt(float(width));
  float scores[maxSource];
  for (int i = 0; i < rows; ++i) {
    for (int h = 0; h < dim; h += width) {
      const float* query = q + i * dim + h;
      float* dst = out + i * dim + h;
      for (int j = 0; j < count; ++j) {
        const float* key = k + j * dim + h;
        float value = 0;
        for (int d = 0; d < width; ++d) value += query[d] * key[d];
        scores[j] = value * scale;
      }
      float high = *std::max_element(scores, scores + count), total = 0;
      float partial[8] = {};
      for (int j = 0; j < count; ++j) {
        scores[j] = float(std::exp(double(scores[j] - high)));
        partial[j & (lanes - 1)] += scores[j];
      }
      for (int j = 0; j < lanes; ++j) total += partial[j];

      std::fill_n(dst, width, 0.f);
      for (int j = 0; j < count; ++j) {
        const float* value = v + j * dim + h;
        float prob = scores[j] / total;
        for (int d = 0; d < width; ++d) dst[d] += value[d] * prob;
      }
    }
  }
}

void recurrent(float* cell, float* x, const float* gate) {
  for (int i = 0; i < dim; ++i) {
    float e = float(std::exp(double(std::min(80.f, gate[i]))));
    float f = e / (1.f + e);
    cell[i] = f * cell[i] + (1.f - f) * x[i];
    x[i] = std::max(0.f, cell[i]);
  }
}

}
