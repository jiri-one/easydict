#include "translate.h"
#include "cancel.h"
#include "model.h"
#include "text.h"
#include <algorithm>
#include <atomic>
#include <cstdio>
#include <cstring>
#include <stdexcept>
#include <thread>
#include <utility>

namespace {

using View = std::string_view;

struct Part {
  View before;
  ed::Tokens ids;
  std::string result;
};

std::vector<Part> split(const ed::Tokenizer& tokenizer, View text) {
  std::vector<Part> parts;
  for (View sentence: ed::sentences(text)) {
    auto ids = tokenizer.encode(sentence);
    if (ids.empty()) continue;
    View before = text.substr(0, sentence.data() - text.data());
    text.remove_prefix(before.size() + sentence.size());
    for (size_t i = 0; i < ids.size();) {
      size_t n = tokenizer.chunkSize(ids, i);
      if (n == ids.size()) {
        ids.push_back(0);
        parts.push_back({before, std::move(ids), {}});
        break;
      }
      parts.push_back({before, ed::Tokens(n + 1), {}});
      std::copy_n(ids.data() + i, n, parts.back().ids.data());
      i += n;
      if (i < ids.size()) before = tokenizer.startsWord(ids[i]) ? " " : "";
    }
  }
  parts.push_back({text, {}, {}});
  return parts;
}

char* translate(const char* directory, View text, const volatile int32_t* cancel) {
  ed::Model model(directory);
  auto parts = split(model.tokenizer, text);
  std::vector<Part*> jobs;
  jobs.reserve(parts.size());
  for (auto& part: parts) if (!part.ids.empty()) jobs.push_back(&part);
  std::sort(jobs.begin(), jobs.end(), [](Part* a, Part* b) { return a->ids.size() > b->ids.size(); });

  std::atomic<size_t> next{0};
  std::atomic<bool> failed{false};
  auto work = [&] {
    try {
      while (!failed) {
        size_t i = next++;
        if (i >= jobs.size()) break;
        jobs[i]->result = model.tokenizer.decode(model.run(jobs[i]->ids, cancel));
      }
    } catch (...) {
      failed = true;
    }
  };
  std::vector<std::thread> threads;
  size_t count = std::min<size_t>({jobs.size(), std::thread::hardware_concurrency(), 4});
  try {
    while (threads.size() + 1 < count) threads.emplace_back(work);
  } catch (...) {
    // The caller can finish the work if the OS refuses another thread.
  }
  work();
  for (auto& thread: threads) thread.join();
  if (ed::cancelled(cancel)) return nullptr;
  if (failed) throw std::runtime_error("The translation failed");

  std::string result;
  for (const auto& part: parts) (result += part.before) += part.result;
  size_t size = result.size() + 1;
  return static_cast<char*>(std::memcpy(new char[size], result.c_str(), size));
}

}

extern "C" {

char* ed_translate(const char* directory, const char* text, const volatile int32_t* cancel,
                   char* error, size_t error_size) {
  *error = 0;
  try {
    return translate(directory, text, cancel);
  } catch (const std::exception& e) {
    std::snprintf(error, error_size, "%s", e.what());
    return nullptr;
  }
}

void ed_text_free(char* text) { delete[] text; }

int ed_detect_language(const char* text) { return ed::language(text); }

}
