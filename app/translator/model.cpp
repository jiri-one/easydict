#include "model.h"
#include "cancel.h"
#include "kernels.h"
#include <algorithm>
#include <bitset>
#include <cmath>
#include <cstring>
#include <map>
#include <stdexcept>
#ifdef _WIN32
#define NOMINMAX
#include <filesystem>
#include <windows.h>
#else
#include <fcntl.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>
#endif

namespace ed {
namespace {

using View = std::string_view;

constexpr int ffn = 1536, encoderDepth = 6, decoderDepth = 4;

void require(bool ok) {
  if (!ok) throw std::runtime_error("Not a translation model this version knows");
}

View take(View& data, uint64_t size) {
  require(size <= data.size());
  auto slice = data.substr(0, size_t(size));
  data.remove_prefix(size_t(size));
  return slice;
}

template<class T>
T read(View& data) {
  T value;
  std::memcpy(&value, take(data, sizeof value).data(), sizeof value);
  return value;
}

class Parameters {
  std::map<View, View> tensors;

public:
  explicit Parameters(View file) {
    struct Header {
      uint64_t nameSize, type, rank, size;
    };
    require(read<uint64_t>(file) == 1);
    std::vector<Header> headers;
    for (auto count = read<uint64_t>(file); headers.size() < count;) headers.push_back(read<Header>(file));
    std::vector<View> names;
    for (const auto& h: headers) names.push_back(take(file, h.nameSize).data());
    for (const auto& h: headers) take(file, h.rank * sizeof(int32_t));
    take(file, read<uint64_t>(file));
    for (size_t i = 0; i < headers.size(); ++i) tensors[names[i]] = take(file, headers[i].size);
  }

  template<class T>
  const T* get(const std::string& name, size_t count) const {
    auto it = tensors.find(name);
    require(it != tensors.end() && it->second.size() >= count * sizeof(T));
    return reinterpret_cast<const T*>(it->second.data());
  }
};

struct Projection {
  int input, output;
  const int8_t* weights;
  const float* bias;
  float alpha, multiplier, scale;

  Projection(const Parameters& p, const std::string& name, const std::string& biasName, int in, int out):
      input(in), output(out), weights(p.get<int8_t>(name, in * out + sizeof multiplier)),
      bias(biasName.empty() ? nullptr : p.get<float>(biasName, out)),
      alpha(*p.get<float>((name == "Wemb" ? "none" : name) + "_QuantMultA", 1)),
      multiplier(*reinterpret_cast<const float*>(weights + in * out)), scale(1.f / (alpha * multiplier)) {}
};

struct Norm {
  const float *weight, *bias;

  Norm(const Parameters& p, const std::string& name):
      weight(p.get<float>(name + "_ln_scale", dim)), bias(p.get<float>(name + "_ln_bias", dim)) {}

  void add(float* x, const float* y, int rows) const { normalize(x, y, weight, bias, rows); }
};

struct Layer {
  Projection query, key, value, output, up, down;
  Norm attentionNorm, ffnNorm;

  Layer(const Parameters& p, const std::string& att, const std::string& ff):
      query(p, att + "_Wq", att + "_bq", dim, dim), key(p, att + "_Wk", att + "_bk", dim, dim),
      value(p, att + "_Wv", att + "_bv", dim, dim), output(p, att + "_Wo", att + "_bo", dim, dim),
      up(p, ff + "_W1", ff + "_b1", dim, ffn), down(p, ff + "_W2", ff + "_b2", ffn, dim),
      attentionNorm(p, att + "_Wo"), ffnNorm(p, ff + "_ffn") {}
};

struct DecoderLayer: Layer {
  Projection input, forget;
  Norm cellNorm;

  DecoderLayer(const Parameters& p, const std::string& name):
      Layer(p, name + "_context", name + "_ffn"), input(p, name + "_rnn_W", "", dim, dim),
      forget(p, name + "_rnn_Wf", name + "_rnn_bf", dim, dim), cellNorm(p, name + "_rnn_ffn") {}
};

class Shortlist {
  static constexpr int frequent = 50;
  const uint64_t* offsets;
  const uint32_t* ids;

public:
  explicit Shortlist(View file) {
    auto header = reinterpret_cast<const uint64_t*>(file.data());
    require(file.size() >= 48 && header[0] == 0xf11a48d5013417f5ULL && header[2] == frequent &&
            header[4] == vocabulary + 1 && file.size() == 48 + header[4] * 8 + header[5] * 4);
    offsets = header + 6;
    ids = reinterpret_cast<const uint32_t*>(offsets + header[4]);
  }

  Tokens select(const Tokens& source) const {
    std::bitset<vocabulary> used;
    for (int i = 0; i < frequent; ++i) used.set(i);
    for (Id id: source) {
      used.set(id);
      for (auto i = offsets[id]; i < offsets[id + 1]; ++i) used.set(ids[i]);
    }
    // Marian fills the list up to a multiple of 8, and these words can win too.
    size_t count = used.count();
    for (int i = frequent; count % 8; ++i) {
      if (used[i]) continue;
      used.set(i);
      ++count;
    }
    Tokens result;
    result.reserve(count);
    for (int i = 0; i < vocabulary; ++i) if (used[i]) result.push_back(Id(i));
    return result;
  }
};

}

Model::File::File(const std::string& path) {
#ifdef _WIN32
  HANDLE file = CreateFileW(std::filesystem::u8path(path).c_str(), GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_DELETE,
                            nullptr, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr);
  LARGE_INTEGER size{};
  void* start = nullptr;
  if (file != INVALID_HANDLE_VALUE) {
    GetFileSizeEx(file, &size);
    if (HANDLE mapping = CreateFileMappingW(file, nullptr, PAGE_READONLY, 0, 0, nullptr)) {
      start = MapViewOfFile(mapping, FILE_MAP_READ, 0, 0, 0);
      CloseHandle(mapping);
    }
    CloseHandle(file);
  }
  if (!start) throw std::runtime_error("Cannot open " + path);
  bytes = View(static_cast<const char*>(start), size_t(size.QuadPart));
#else
  int file = open(path.c_str(), O_RDONLY | O_CLOEXEC);
  struct stat info{};
  void* start = fstat(file, &info) ? MAP_FAILED
                                   : mmap(nullptr, size_t(info.st_size), PROT_READ, MAP_PRIVATE, file, 0);
  close(file);
  if (start == MAP_FAILED) throw std::runtime_error("Cannot open " + path);
  bytes = View(static_cast<const char*>(start), size_t(info.st_size));
  // Linux reads ahead at most one device request per call.
  constexpr size_t request = 1 << 17;
  for (size_t i = 0; i < bytes.size(); i += request)
    madvise(static_cast<char*>(start) + i, std::min(request, bytes.size() - i), MADV_WILLNEED);
#endif
}

Model::File::~File() {
#ifdef _WIN32
  UnmapViewOfFile(bytes.data());
#else
  munmap(const_cast<char*>(bytes.data()), bytes.size());
#endif
}

struct Model::Network {
  Dot dot = selectDot();
  Shortlist shortlist;
  Projection embedding;
  std::vector<Layer> encoder;
  std::vector<DecoderLayer> decoder;
  float frequencies[dim / 2];

  Network(const Parameters& p, View shortlist):
      shortlist(shortlist), embedding(p, "Wemb", "decoder_ff_logit_out_b", dim, vocabulary) {
    encoder.reserve(encoderDepth);
    decoder.reserve(decoderDepth);
    for (int i = 1; i <= encoderDepth; ++i) {
      auto name = "encoder_l" + std::to_string(i);
      encoder.emplace_back(p, name + "_self", name + "_ffn");
    }
    for (int i = 1; i <= decoderDepth; ++i) decoder.emplace_back(p, "decoder_l" + std::to_string(i));
    float step = std::log(10000.f) / (dim / 2 - 1);
    for (int i = 0; i < dim / 2; ++i) frequencies[i] = float(std::exp(double(-i * step)));
  }

  void embed(float* x, int pos, int id) const {
    for (int j = 0; j < dim / 2; ++j) {
      float angle = pos * frequencies[j];
      x[j] = float(std::sin(double(angle)));
      x[j + dim / 2] = float(std::cos(double(angle)));
    }
    if (id < 0) return;
    const float scale = std::sqrt(float(dim)), inverse = 1.f / embedding.multiplier;
    for (int j = 0; j < dim; ++j) x[j] += scale * (embedding.weights[id * dim + j] * inverse);
  }
};

Model::Model(const std::string& directory):
    model(directory + "/model.bin"), shortlist(directory + "/shortlist.bin"), vocab(directory + "/vocabulary.spm"),
    network(std::make_unique<Network>(Parameters(model.bytes), shortlist.bytes)), tokenizer(vocab.bytes) {}

Model::~Model() = default;

Tokens Model::run(const Tokens& source, const volatile int32_t* cancel) const {
  const auto& net = *network;
  const auto candidates = net.shortlist.select(source);
  const int n = int(source.size()), size = n * dim, limit = int(candidates.size());
  std::vector<int8_t> quantized(n * ffn);
  std::vector<float> buffer(size * (2 + 2 * decoderDepth) + n * ffn + decoderDepth * dim + limit);
  float *x = buffer.data(), *y = x + size, *wide = y + size, *memory = wide + n * ffn;
  float *cells = memory + 2 * decoderDepth * size, *logits = cells + decoderDepth * dim;

  auto apply = [&](const Projection& p, const float* in, float* out, int rows) {
    if (cancelled(cancel)) throw std::runtime_error("Cancelled");
    quantize(in, quantized.data(), rows * p.input, p.alpha);
    multiply(net.dot, quantized.data(), p.weights, rows, p.input, p.output, p.scale, p.bias, out);
  };
  auto transform = [&](const Layer& layer, int rows, const float* keys, const float* values) {
    apply(layer.query, x, y, rows);
    attention(y, keys, values, wide, rows, n);
    apply(layer.output, wide, y, rows);
    layer.attentionNorm.add(x, y, rows);
    apply(layer.up, x, wide, rows);
    for (int i = 0; i < rows * ffn; ++i) wide[i] = std::max(0.f, wide[i]);
    apply(layer.down, wide, y, rows);
    layer.ffnNorm.add(x, y, rows);
  };

  for (int i = 0; i < n; ++i) net.embed(x + i * dim, i, source[i]);
  for (const auto& layer: net.encoder) {
    float *keys = wide + size, *values = keys + size;
    apply(layer.key, x, keys, n);
    apply(layer.value, x, values, n);
    transform(layer, n, keys, values);
  }
  for (int i = 0; i < decoderDepth; ++i) {
    apply(net.decoder[i].key, x, memory + 2 * i * size, n);
    apply(net.decoder[i].value, x, memory + (2 * i + 1) * size, n);
  }

  Tokens result;
  result.reserve(2 * n);
  for (int pos = 0, previous = -1; pos < 2 * n; ++pos) {
    net.embed(x, pos, previous);
    for (int i = 0; i < decoderDepth; ++i) {
      const auto& layer = net.decoder[i];
      apply(layer.input, x, y, 1);
      apply(layer.forget, x, wide, 1);
      recurrent(cells + i * dim, y, wide);
      layer.cellNorm.add(x, y, 1);
      transform(layer, 1, memory + 2 * i * size, memory + (2 * i + 1) * size);
    }
    const auto& e = net.embedding;
    quantize(x, quantized.data(), dim, e.alpha);
    multiply(net.dot, quantized.data(), e.weights, 1, dim, limit, e.scale, e.bias, logits, candidates.data());
    // Only the end-of-sentence marker can win among control symbols.
    int best = 0;
    for (int j = firstByte; j < limit; ++j) if (logits[j] > logits[best]) best = j;
    previous = candidates[best];
    if (!previous) break;
    result.push_back(Id(previous));
  }
  return result;
}

}
