#include "translate.h"
#include <iostream>
#include <iterator>
#include <string>

int main(int argc, char** argv) {
  if (argc != 2) {
    std::cerr << "Usage: easydict-translate DIRECTORY < input.txt\n";
    return 2;
  }
  std::string text(std::istreambuf_iterator<char>(std::cin), {});
  char error[256];
  char* translation = ed_translate(argv[1], text.c_str(), nullptr, error, sizeof error);
  if (!translation) {
    std::cerr << error << '\n';
    return 1;
  }
  std::cout << translation;
  ed_text_free(translation);
}
