#pragma once
#include <cstdint>
#include <string>
#include <string_view>
#include <vector>

namespace ed {

using Id = uint16_t;
using Tokens = std::vector<Id>;
constexpr int vocabulary = 32000;
// The control symbols come before the 256 single bytes, the words after them.
constexpr int firstByte = 7, firstWord = firstByte + 256;
constexpr int maxSource = 128;

uint32_t nextChar(std::string_view text, size_t& pos);

class Tokenizer {
public:
  explicit Tokenizer(std::string_view file);
  Tokens encode(std::string_view text) const;
  std::string decode(const Tokens& ids) const;
  size_t chunkSize(const Tokens& ids, size_t offset) const;
  bool startsWord(Id id) const;

private:
  struct Piece {
    std::string_view text;
    float score;
  };
  std::vector<Piece> pieces;
  std::vector<Id> index;
  std::string_view trie, replacements;
  float penalty = 0;
  size_t longest = 0;

  std::string normalize(std::string_view text) const;
};

}
