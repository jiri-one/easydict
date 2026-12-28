#include "tokenizer.h"
#include <algorithm>
#include <cstring>
#include <stdexcept>

namespace ed {
namespace {

using View = std::string_view;
constexpr View space = "▁";

void check(bool valid) {
  if (!valid) throw std::runtime_error("Not a SentencePiece vocabulary this version knows");
}

template<class T>
T read(View data, size_t pos = 0) {
  check(pos + sizeof(T) <= data.size());
  T value;
  std::memcpy(&value, data.data() + pos, sizeof value);
  return value;
}

uint64_t varint(View& data) {
  uint64_t value = 0;
  for (int shift = 0;; shift += 7) {
    check(!data.empty() && shift < 64);
    uint8_t c = data.front();
    data.remove_prefix(1);
    value |= uint64_t(c & 127) << shift;
    if (c < 128) return value;
  }
}

template<class Visit>
void fields(View data, Visit visit) {
  while (!data.empty()) {
    uint64_t tag = varint(data), type = tag & 7;
    if (type == 0) varint(data);
    uint64_t size = type == 2 ? varint(data) : type == 5 ? 4 : 0;
    check(size <= data.size());
    visit(int(tag >> 3), data.substr(0, size_t(size)));
    data.remove_prefix(size_t(size));
  }
}

uint32_t offset(uint32_t node) {
  return (node >> 10) << ((node & 512) ? 8 : 0);
}

uint32_t hashByte(uint32_t hash, unsigned char c) {
  return (hash ^ c) * 16777619u;
}

bool isByte(Id id) { return id >= firstByte && id < firstWord; }

}

uint32_t nextChar(View text, size_t& pos) {
  unsigned char first = text[pos++];
  if (first < 0x80) return first;
  if (first < 0xc2 || first > 0xf4) return 0xfffd;
  size_t n = first < 0xe0 ? 1 : first < 0xf0 ? 2 : 3;
  if (text.size() - pos < n) return 0xfffd;
  uint32_t cp = first & (0x3f >> n);
  for (size_t j = 0; j < n; ++j) {
    unsigned char c = text[pos + j];
    if ((c & 0xc0) != 0x80) return 0xfffd;
    cp = (cp << 6) | (c & 63);
  }
  if ((n == 2 && cp < 0x800) || (n == 3 && cp < 0x10000) || cp > 0x10ffff ||
      (cp >= 0xd800 && cp <= 0xdfff)) return 0xfffd;
  pos += n;
  return cp;
}

Tokenizer::Tokenizer(View file): index(65536) {
  pieces.reserve(vocabulary);
  fields(file, [&](int field, View value) {
    if (field == 1) {
      View text;
      float score = 0;
      fields(value, [&](int key, View s) {
        if (key == 1) text = s;
        if (key == 2) score = read<float>(s);
      });
      size_t id = pieces.size();
      check(id < vocabulary && text.size() < 256);
      pieces.push_back({text, score});
      if (id < firstWord) return;
      longest = std::max(longest, text.size());
      penalty = std::min(penalty, score - 10);
      uint32_t hash = 0;
      for (unsigned char c: text) hash = hashByte(hash, c);
      uint16_t slot = hash >> 16;
      while (index[slot]) ++slot;
      index[slot] = Id(id);
    } else if (field == 3) {
      fields(value, [&](int key, View map) {
        if (key != 2) return;
        size_t size = read<uint32_t>(map);
        check(size < map.size() - 4);
        trie = map.substr(4, size);
        replacements = map.substr(4 + size);
      });
    }
  });
  check(pieces.size() == vocabulary && !trie.empty());
}

std::string Tokenizer::normalize(View text) const {
  std::string result(space);
  bool spaced = true;
  auto node = [&](size_t i) { return read<uint32_t>(trie, 4 * i); };
  for (size_t i = 0; i < text.size();) {
    size_t base = offset(node(0)), end = i;
    View part;
    for (size_t j = i; j < text.size(); ++j) {
      auto byte = static_cast<unsigned char>(text[j]);
      size_t at = base ^ byte;
      uint32_t unit = node(at);
      if ((unit & 0x800000ffu) != byte) break;
      base = at ^ offset(unit);
      if (unit & 256) {
        part = replacements.data() + (node(base) & 0x7fffffffu);
        end = j + 1;
      }
    }
    if (end == i) {
      auto c = nextChar(text, end);
      part = c == 0xfffd ? View("�") : text.substr(i, end - i);
    }
    for (char c: part) {
      if (c != ' ') result += c;
      else if (!spaced) result += space;
      spaced = c == ' ';
    }
    i = end;
  }
  if (spaced) result.resize(result.size() - space.size());
  return result;
}

Tokens Tokenizer::encode(View text) const {
  const std::string normalized = normalize(text);
  const View s(normalized);
  struct Step {
    float score = 0;
    Id id = 0;
    uint8_t length = 0;
  };
  std::vector<Step> path(s.size() + 1);
  for (size_t i = 0, end = 0; i < s.size(); i = end) {
    nextChar(s, end);
    auto relax = [&](size_t j, Id id, float score) {
      float total = path[i].score + score;
      if (!path[j].length || total > path[j].score) path[j] = {total, id, uint8_t(j - i)};
    };
    bool single = false;
    uint32_t hash = 0;
    for (size_t j = i; j < s.size() && j - i < longest; ++j) {
      hash = hashByte(hash, s[j]);
      for (uint16_t slot = hash >> 16; index[slot]; ++slot) {
        Id id = index[slot];
        if (pieces[id].text != s.substr(i, j + 1 - i)) continue;
        relax(j + 1, id, pieces[id].score);
        if (j + 1 == end) single = true;
        break;
      }
    }
    if (!single) relax(end, 0, penalty);
  }
  Tokens result;
  for (size_t i = s.size(); i; i -= path[i].length) {
    if (path[i].id) result.push_back(path[i].id);
    else for (int j = 1; j <= path[i].length; ++j)
      result.push_back(firstByte + static_cast<unsigned char>(s[i - j]));
  }
  std::reverse(result.begin(), result.end());
  return result;
}

std::string Tokenizer::decode(const Tokens& ids) const {
  std::string result;
  for (size_t i = 0; i < ids.size();) {
    if (isByte(ids[i])) {
      std::string bytes;
      while (i < ids.size() && isByte(ids[i])) bytes += char(ids[i++] - firstByte);
      for (size_t j = 0; j < bytes.size();) {
        size_t start = j;
        uint32_t c = nextChar(bytes, j);
        if (!c || c == 0xfffd) result += "�";
        else result.append(bytes, start, j - start);
      }
      continue;
    }
    View piece = pieces[ids[i]].text;
    if (startsWord(ids[i])) {
      if (i) result += ' ';
      piece.remove_prefix(space.size());
    }
    result += piece;
    ++i;
  }
  return result;
}

bool Tokenizer::startsWord(Id id) const {
  return pieces[id].text.substr(0, space.size()) == space;
}

size_t Tokenizer::chunkSize(const Tokens& ids, size_t offset) const {
  size_t remaining = ids.size() - offset;
  if (remaining < maxSource) return remaining;
  const Id* start = ids.data() + offset;
  size_t limit = maxSource - 1;
  // Keep UTF-8 continuation bytes with their leading byte.
  while (limit > 0 && start[limit] >= firstByte + 128 && start[limit] < firstByte + 192) --limit;
  size_t cut = 0;
  for (size_t i = limit; i > 0; --i) {
    if (!startsWord(start[i])) continue;
    if (!cut) cut = i;
    if (View(".,;:!?").find(pieces[start[i - 1]].text.back()) != View::npos) return i;
  }
  return cut ? cut : limit;
}

}
