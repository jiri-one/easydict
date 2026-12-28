#include "text.h"
#include "letter_pairs.h"
#include "tokenizer.h"
#include <string>

namespace ed {
namespace {

using View = std::string_view;

bool digit(uint32_t c) { return c >= '0' && c <= '9'; }

bool letter(uint32_t c) {
  return (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') ||
         (c >= 0xc0 && c <= 0x24f && c != 0xd7 && c != 0xf7) || (c >= 0x1e00 && c <= 0x1eff);
}

bool upper(uint32_t c) {
  return (c >= 'A' && c <= 'Z') || (c >= 0xc0 && c <= 0xde && c != 0xd7) ||
         std::u32string_view(U"ČĎĚŇŘŠŤŮŽ").find(c) != std::u32string_view::npos;
}

bool lineBreak(uint32_t c) {
  return c == '\n' || c == '\r' || c == 0x2028 || c == 0x2029 || c == 0x85;
}

bool space(uint32_t c) {
  return (c >= 9 && c <= 13) || c == ' ' || c == 0xa0 || c == 0x1680 ||
         (c >= 0x2000 && c <= 0x200a) || c == 0x202f || c == 0x205f ||
         c == 0x3000 || lineBreak(c);
}

bool stop(uint32_t c) {
  return c == '.' || c == '?' || c == '!' || c == 0x2026;
}

bool closing(uint32_t c) {
  return std::u32string_view(U"\"'”’“»›)]}").find(c) != std::u32string_view::npos;
}

bool in(View list, View word) {
  if (word.empty()) return false;
  size_t i = 0;
  while ((i = list.find(word, i)) != View::npos) {
    auto end = i + word.size();
    if ((!i || list[i - 1] == ' ') && (end == list.size() || list[end] == ' ')) return true;
    ++i;
  }
  return false;
}

View sentenceStart(View text) {
  for (size_t i = 0; i < text.size();) {
    size_t start = i;
    auto c = nextChar(text, i);
    if (lineBreak(c)) break;
    if (space(c)) continue;
    if (start && (upper(c) || digit(c) || std::u32string_view(U"\"'„“‘‚«‹([{—–-").find(c) != View::npos))
      return text.substr(start);
    break;
  }
  return {};
}

bool abbreviation(View word, bool beforeNumber) {
  if (word.empty() || word.size() > 12) return false;
  size_t i = 0;
  // "So did I." ends a sentence.
  if (word != "I" && upper(nextChar(word, i)) && (i == word.size() || word.find('.') != View::npos)) return true;
  std::string lower(word);
  for (auto& ch: lower) if (ch >= 'A' && ch <= 'Z') ch += 32;
  if (beforeNumber && in("no fig", lower)) return true;
  return in("mr mrs ms dr prof rev sr jr st gen capt lt col hon e.g i.e vs p pp "
            "např tzv č Č str ing mgr mudr judr phdr bc doc sv ul nám odst tel tj př srov", lower);
}

bool date(View text, size_t dot, View next) {
  if (!dot || !digit(text[dot - 1])) return false;
  size_t before = dot;
  while (before && digit(text[before - 1])) --before;
  if (dot - before > 2) return false;
  size_t digits = 0;
  while (digits < next.size() && digit(next[digits])) ++digits;
  return (digits && digits <= 2 && digits < next.size() && next[digits] == '.') ||
         (digits == 4 && (next[0] == '1' || next[0] == '2'));
}

}

std::vector<View> sentences(View text) {
  std::vector<View> result;
  size_t start = 0, end = 0, word = 0;
  bool hasLetter = false;
  auto finish = [&] {
    if (hasLetter) result.push_back(text.substr(start, end - start));
    hasLetter = false;
    start = end;
  };
  for (size_t i = 0; i < text.size();) {
    size_t pos = i;
    auto c = nextChar(text, i);
    if (lineBreak(c)) finish();
    if (letter(c)) hasLetter = true;
    else if (c != '.') word = i;
    if (space(c)) continue;
    if (start == end) start = pos;
    end = i;
    if (!stop(c)) continue;
    while (i < text.size()) {
      size_t next = i;
      uint32_t tail = nextChar(text, next);
      if (!stop(tail) && !closing(tail)) break;
      end = i = next;
    }
    auto next = sentenceStart(text.substr(end));
    if (next.empty()) continue;
    if (c == '.' && end == pos + 1 &&
        (abbreviation(text.substr(word, pos - word), digit(next.front())) || date(text, pos, next))) continue;
    finish();
  }
  finish();
  return result;
}

int language(View text) {
  constexpr std::u32string_view marks = U"áčďéěíňóřšťúůýžÁČĎÉĚÍŇÓŘŠŤÚŮÝŽ";
  constexpr View latin = "acdeeinorstuuyz";
  int score = 0, previous = 0;
  std::string word;
  auto add = [&](uint32_t c) {
    int current = c < 128 && letter(c) ? (c | 32) - 'a' + 1 : 0;
    score += letterPairs[previous][current] - 'n';
    previous = current;
    if (current) {
      word += char(c | 32);
      return;
    }
    if (in("se v na je ze s z si jsem ale o tak pro ve za co k jako jak po uz od jsou mi kdyz jen nebo byl bude ja",
           word)) score += 16;
    if (in("the and of in is for that you it on with this was be as are have at he not but from my or we an your all "
           "so his", word)) score -= 16;
    word.clear();
  };
  for (size_t i = 0; i < text.size() && i < 8192;) {
    auto c = nextChar(text, i);
    auto mark = marks.find(c);
    bool combining = c == 0x301 || c == 0x30a || c == 0x30c;
    if (mark != std::u32string_view::npos || combining) score += 20;
    if (!combining) add(mark == std::u32string_view::npos ? c : latin[mark % latin.size()]);
  }
  add(' ');
  return score > 0;
}

}
