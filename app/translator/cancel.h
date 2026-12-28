#pragma once
#include <cstdint>

namespace ed {

inline bool cancelled(const volatile int32_t* flag) {
#ifdef _MSC_VER
  return flag && *flag;
#else
  return flag && __atomic_load_n(flag, __ATOMIC_RELAXED);
#endif
}

}
