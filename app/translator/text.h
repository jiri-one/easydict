#pragma once
#include <string_view>
#include <vector>

namespace ed {

std::vector<std::string_view> sentences(std::string_view text);
int language(std::string_view text);

}
