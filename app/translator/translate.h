#pragma once
#include <stddef.h>
#include <stdint.h>

#ifdef _WIN32
#define ED_API __declspec(dllexport)
#else
#define ED_API __attribute__((visibility("default")))
#endif

#ifdef __cplusplus
extern "C" {
#endif

/* The directory holds model.bin, shortlist.bin and vocabulary.spm. NULL means
   that the translation was cancelled, or that it failed if error is not empty. */
ED_API char* ed_translate(const char* directory, const char* text, const volatile int32_t* cancel,
                          char* error, size_t error_size);
ED_API void ed_text_free(char* text);

/* 0 English, 1 Czech */
ED_API int ed_detect_language(const char* text);

#ifdef __cplusplus
}
#endif
