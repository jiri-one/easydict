#include "kernels.h"
#include "text.h"
#include "tokenizer.h"
#include "translate.h"
#include <algorithm>
#include <cmath>
#include <fstream>
#include <iostream>
#include <iterator>
#include <random>
#include <stdexcept>
#include <string>

namespace {

void check(bool valid, const char* message) {
  if (!valid) throw std::runtime_error(message);
}

void text() {
  using ed::sentences;
  using Views = std::vector<std::string_view>;
  check(sentences(" \t\r\n\n").empty(), "Empty lines");
  check(sentences("  One.   Two!  \r\nThree?\n\n  Four… Next. ") ==
        Views{"One.", "Two!", "Three?", "Four…", "Next."}, "Line boundaries");
  check(sentences("„Kam jdeš?“ zeptal se. \"Stop!\" he cried.") ==
        Views{"„Kam jdeš?“ zeptal se.", "\"Stop!\" he cried."}, "Direct speech");
  check(sentences("Mr. J. Smith is here, e.g. today. (Fine!) Now what?") ==
        Views{"Mr. J. Smith is here, e.g. today.", "(Fine!)", "Now what?"}, "English titles");
  check(sentences("No. So did I. See No. 5 and Fig. 2.") ==
        Views{"No.", "So did I.", "See No. 5 and Fig. 2."}, "Short words");
  check(sentences("Viz např. tzv. Pražský hrad, č. 3, str. 17. Dnes.") ==
        Views{"Viz např. tzv. Pražský hrad, č. 3, str. 17.", "Dnes."}, "Czech abbreviations");
  check(sentences("Dne 5. května v 19. století. Bylo 5. 5. 1890. Pi is 3.14.") ==
        Views{"Dne 5. května v 19. století.", "Bylo 5. 5. 1890.", "Pi is 3.14."}, "Dates");
  check(sentences("“Mr. Smith?” – „Ing. Novák, (např. Jan).“ Dne 5.\u00a05.\u00a01890 (No.\u00a05).") ==
        Views{"“Mr. Smith?”", "– „Ing. Novák, (např. Jan).“", "Dne 5.\u00a05.\u00a01890 (No.\u00a05)."},
        "Quotes and no-break spaces");
  check(sentences(" 1.23 *** 😀 \nČ\n42") == Views{"Č"}, "Only sentences with letters");

  for (auto s: {"Dobry den, jak se dnes mas?", "Jak se máš?", "Kde je nádraží?", "okno", "nadrazi", "KDE JSI",
                "To je dobre.", "Děkuji.", "Kolik je hodin?", "Karel Čapek se narodil v roce 1890.", "c\u030ca\u0301p"})
    check(ed_detect_language(s) == 1, s);
  for (auto s: {"Karel Čapek was born in 1890.", "I am here.", "How are you?", "window", "WHERE", "dogs",
                "What is this?", "Good morning everyone", "Where is the station?", "", "123"})
    check(ed_detect_language(s) == 0, s);

  size_t i = 0;
  std::string_view s = "č😀\xc0\xaf\xed\xa0\x80\xf4\x90\x80\x80\xe0";
  check(ed::nextChar(s, i) == 0x10d && ed::nextChar(s, i) == 0x1f600, "UTF-8");
  while (i < s.size()) {
    size_t before = i;
    check(ed::nextChar(s, i) == 0xfffd && i == before + 1, "Invalid UTF-8");
  }
}

void kernels() {
  std::mt19937 rng(42);
  constexpr int rows = 9, cols = 8;
  for (int n: {32, 64, 256, 384, 1536}) {
    std::vector<int8_t> a(rows * n), b(cols * n);
    for (auto& x: a) x = int8_t(int(rng() % 255) - 127);
    for (auto& x: b) x = int8_t(int(rng() % 256) - 128);
    std::fill_n(a.begin(), n, 127);
    std::fill_n(a.begin() + n, n, -127);
    std::fill_n(b.begin(), n, 127);
    std::fill_n(b.begin() + n, n, -128);
    float bias[cols] = {0, 1, -3, 5, -12, 4, 8, 2}, out[rows * cols];
    const uint16_t ids[cols] = {3, 4, 7, 0, 1, 2, 6, 5};
    for (auto dot: {ed::baseline, ed::selectDot()}) {
      for (bool select: {false, true}) {
        ed::multiply(dot, a.data(), b.data(), rows, n, cols, .125f, bias, out, select ? ids : nullptr);
        for (int i = 0; i < rows; ++i) {
          for (int j = 0; j < cols; ++j) {
            int id = select ? ids[j] : j;
            int total = 0;
            for (int k = 0; k < n; ++k) total += a[i * n + k] * b[id * n + k];
            check(out[i * cols + j] == total * .125f + bias[id], "Integer product");
          }
        }
      }
    }
  }
  float f[81];
  int8_t q[81];
  for (int i = 0; i < 81; ++i) f[i] = (i - 40) * .5f;
  for (float scale: {1.f, 7.f, 1.375f}) {
    ed::quantize(f, q, 81, scale);
    for (int i = 0; i < 81; ++i)
      check(q[i] == std::clamp(std::nearbyint(f[i] * scale), -127.f, 127.f), "Quantization");
  }
  float key[2 * ed::dim], value[2 * ed::dim], output[ed::dim];
  for (int i = 0; i < 2 * ed::dim; ++i) {
    key[i] = i % ed::dim + 1;
    value[i] = i + 1;
  }
  ed::attention(key, key, value, output, 1, 2);
  for (int i = 0; i < ed::dim; ++i) check(output[i] == i + 1 + ed::dim / 2, "Attention");
}

void models(const std::string& root) {
  for (std::string name: {"en-cs", "cs-en"}) {
    auto directory = root + "/" + name;
    char error[256];
    auto translate = [&](const std::string& text, const int32_t* cancel) {
      return ed_translate(directory.c_str(), text.c_str(), cancel, error, sizeof error);
    };
    std::string from = "How are you today?", to = "Jak se dnes máš?";
    if (name == "cs-en") std::swap(from, to);
    auto layout = [](std::string s) { return " \t" + s + "   " + s + "\r\n\n 123 ***\n" + s + " \t"; };
    auto* translation = translate(layout(from), nullptr);
    check(translation, error);
    check(layout(to) == translation, "Translation and whitespace");
    ed_text_free(translation);
    int32_t cancel = 1;
    check(!translate(from, &cancel) && !*error, "Cancellation");

    std::ifstream input(directory + "/vocabulary.spm", std::ios::binary);
    std::string bytes(std::istreambuf_iterator<char>(input), {});
    ed::Tokenizer t(bytes);
    for (auto text: {"<unk>", "</s>", "__source__", "__target__", "__done__", "__start__", "__end__"}) {
      auto ids = t.encode(text);
      check(std::all_of(ids.begin(), ids.end(), [](auto id) { return id >= ed::firstByte; }), "Control symbols");
      check(t.decode(ids) == text, "Literal control text");
    }
    check(t.decode(t.encode("  ﬁ\t½  ＡＢＣ")) == "fi 1⁄2 ABC", "NFKC");
    check(t.decode(t.encode("c\u030cau,\u00a0světe!")) == "čau, světe!", "Combining mark");
    check(t.decode(t.encode("\xc0\xfe")) == "��", "Replacement");
    if (name == "en-cs") {
      check(t.encode(" \t hello  \u200bworld\t") == ed::Tokens{4737, 310, 591}, "Whitespace IDs");
      check(t.encode("🍔") == ed::Tokens{271, 247, 166, 148, 155}, "Byte fallback IDs");
    }
    std::string word;
    for (int i = 0; i < 1000; ++i) word += "😀";
    auto tokens = t.encode(word);
    std::string restored;
    for (size_t i = 0; i < tokens.size();) {
      size_t n = t.chunkSize(tokens, i);
      check(n && n < ed::maxSource, "Length limit");
      restored += t.decode({tokens.begin() + i, tokens.begin() + i + n});
      i += n;
    }
    check(restored == word, "UTF-8 split");
  }
  char error[256];
  check(!ed_translate("missing", "text", nullptr, error, sizeof error) && *error, "Missing model");
}

}

int main(int argc, char** argv) {
  try {
    text();
    kernels();
    if (argc > 1) models(argv[1]);
  } catch (const std::exception& e) {
    std::cerr << e.what() << '\n';
    return 1;
  }
}
