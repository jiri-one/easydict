#include "translate.h"
#include <jni.h>
#include <cstring>
#include <string>

namespace {

// The strings of JNI are not UTF-8 outside the basic plane.
std::string utf8(JNIEnv* env, jbyteArray bytes) {
  std::string result(size_t(env->GetArrayLength(bytes)), 0);
  env->GetByteArrayRegion(bytes, 0, jsize(result.size()), reinterpret_cast<jbyte*>(result.data()));
  return result;
}

}

extern "C" {

JNIEXPORT jint JNICALL
Java_one_jiri_easydict_api_TranslationEngine_detectLanguage(JNIEnv* env, jclass, jbyteArray text) {
  return ed_detect_language(utf8(env, text).c_str());
}

JNIEXPORT jbyteArray JNICALL
Java_one_jiri_easydict_api_TranslationEngine_translate(JNIEnv* env, jclass, jbyteArray directory,
                                                       jbyteArray text, jobject cancel) {
  char error[256];
  char* translation = ed_translate(utf8(env, directory).c_str(), utf8(env, text).c_str(),
                                   static_cast<int32_t*>(env->GetDirectBufferAddress(cancel)), error, sizeof error);
  if (!translation) {
    if (*error) env->ThrowNew(env->FindClass("java/io/IOException"), error);
    return nullptr;
  }
  auto size = jsize(std::strlen(translation));
  jbyteArray result = env->NewByteArray(size);
  if (result) env->SetByteArrayRegion(result, 0, size, reinterpret_cast<jbyte*>(translation));
  ed_text_free(translation);
  return result;
}

}
