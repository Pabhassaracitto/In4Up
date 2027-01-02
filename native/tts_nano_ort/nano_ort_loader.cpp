#include "nano_ort_loader.h"

#include <dlfcn.h>
#include <stdlib.h>
#include <string.h>

namespace {
typedef const OrtApiBase* (*OrtGetApiBaseFn)(void);
}

struct NanoOrtHandle {
  void* dl_handle;
};

extern "C" NanoOrtStatus nano_ort_acquire(const char* soname,
                                          unsigned int api_version,
                                          const OrtApi** out_api,
                                          char* version_buf,
                                          size_t version_len,
                                          NanoOrtHandle** out_handle) {
  if (soname == nullptr || out_api == nullptr || api_version == 0 ||
      out_handle == nullptr) {
    return NANO_ORT_ERR_ARG;
  }
  *out_api = nullptr;
  *out_handle = nullptr;
  // RTLD_NOLOAD: chỉ lấy handle nếu thư viện đã nạp; không nạp mới.
  void* dl = dlopen(soname, RTLD_NOW | RTLD_NOLOAD);
  if (dl == nullptr) {
    return NANO_ORT_ERR_LIB_NOT_LOADED;
  }
  void* sym = dlsym(dl, "OrtGetApiBase");
  if (sym == nullptr) {
    dlclose(dl);
    return NANO_ORT_ERR_NO_SYMBOL;
  }
  const OrtApiBase* base = reinterpret_cast<OrtGetApiBaseFn>(sym)();
  if (base == nullptr) {
    dlclose(dl);
    return NANO_ORT_ERR_NO_SYMBOL;
  }
  if (version_buf != nullptr && version_len > 0) {
    const char* v = base->GetVersionString();
    strncpy(version_buf, v ? v : "", version_len - 1);
    version_buf[version_len - 1] = '\0';
  }
  const OrtApi* api = base->GetApi(api_version);
  if (api == nullptr) {
    dlclose(dl);
    return NANO_ORT_ERR_API_UNAVAILABLE;
  }
  // Thành công: giữ tham chiếu đến khi nano_ort_release. OrtApi trỏ vào thư
  // viện này nên không được dlclose ở đây.
  NanoOrtHandle* h = static_cast<NanoOrtHandle*>(malloc(sizeof *h));
  if (h == nullptr) {
    dlclose(dl);
    return NANO_ORT_ERR_API_UNAVAILABLE;
  }
  h->dl_handle = dl;
  *out_api = api;
  *out_handle = h;
  return NANO_ORT_OK;
}

extern "C" void nano_ort_release(NanoOrtHandle* handle) {
  if (handle == nullptr) return;
  if (handle->dl_handle != nullptr) dlclose(handle->dl_handle);
  free(handle);
}
