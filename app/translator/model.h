#pragma once
#include "tokenizer.h"
#include <memory>

namespace ed {

class Model {
  struct File {
    explicit File(const std::string& path);
    ~File();
    File(const File&) = delete;
    File& operator=(const File&) = delete;
    std::string_view bytes;
  } model, shortlist, vocab;

  struct Network;
  std::unique_ptr<Network> network;

public:
  Tokenizer tokenizer;

  explicit Model(const std::string& directory);
  ~Model();
  // Throws when cancelled.
  Tokens run(const Tokens& source, const volatile int32_t* cancel) const;
};

}
