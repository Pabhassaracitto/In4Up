#include "nano_ort_loader.h"

#include <dlfcn.h>
#include <string.h>

namespace {
typedef const OrtApiBase* (*OrtGetApiBaseFn)(void);
}

extern "C" NanoOrtStatus nano_ort_acquire(const char* soname,
                                          unsigned int api_version,
                                          const OrtApi** out_api,
                                          char* version_buf,
                                          size_t version_len) {
  if (soname == nullptr || out_api == nullptr || api_version == 0) {
    return NANO_ORT_ERR_ARG;
  }
  *out_api = nullptr;
  // RTLD_NOLOAD: chỉ lấy handle nếu thư viện đã nạp; không nạp mới.
  void* handle = dlopen(soname, RTLD_NOW | RTLD_NOLOAD);
  if (handle == nullptr) {
    return NANO_ORT_ERR_LIB_NOT_LOADED;
  }
  void* sym = dlsym(handle, "OrtGetApiBase");
  if (sym == nullptr) {
    dlclose(handle);  // giảm refcount đã tăng bởi dlopen
    return NANO_ORT_ERR_NO_SYMBOL;
  }
  const OrtApiBase* base = reinterpret_cast<OrtGetApiBaseFn>(sym)();
  if (base == nullptr) {
    dlclose(handle);
    return NANO_ORT_ERR_NO_SYMBOL;
  }
  if (version_buf != nullptr && version_len > 0) {
    const char* v = base->GetVersionString();
    strncpy(version_buf, v ? v : "", version_len - 1);
    version_buf[version_len - 1] = '\0';
  }
  const OrtApi* api = base->GetApi(api_version);
  // Không dlclose ở đường thành công: con trỏ OrtApi phải sống cùng thư viện.
  dlclose(handle);
  if (api == nullptr) {
    return NANO_ORT_ERR_API_UNAVAILABLE;
  }
  *out_api = api;
  return NANO_ORT_OK;
}
