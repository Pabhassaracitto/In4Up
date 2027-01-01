// Kiểm thử trên host (không phải Android). Dùng:
//   loader_test                       -> chỉ kiểm đường lỗi
//   loader_test /path/libonnxruntime.so -> thêm kiểm đường thành công
#include <dlfcn.h>
#include <stdio.h>
#include <string.h>

#include "../nano_ort_loader.h"

static int failures = 0;
#define CHECK(cond, msg)                                  \
  do {                                                    \
    if (!(cond)) {                                        \
      printf("FAIL: %s\n", msg);                          \
      failures++;                                         \
    } else {                                              \
      printf("ok: %s\n", msg);                            \
    }                                                     \
  } while (0)

int main(int argc, char** argv) {
  const OrtApi* api = nullptr;
  char ver[64] = {0};

  CHECK(nano_ort_acquire(nullptr, 28, &api, ver, sizeof ver) == NANO_ORT_ERR_ARG,
        "soname NULL -> ERR_ARG");
  CHECK(nano_ort_acquire("libonnxruntime.so", 0, &api, ver, sizeof ver) ==
            NANO_ORT_ERR_ARG,
        "api_version 0 -> ERR_ARG");
  CHECK(nano_ort_acquire("/nonexistent/libnot_loaded.so", 28, &api, ver,
                         sizeof ver) == NANO_ORT_ERR_LIB_NOT_LOADED,
        "thư viện chưa nạp -> ERR_LIB_NOT_LOADED");
  CHECK(api == nullptr, "out_api vẫn NULL khi lỗi");

  if (argc > 1) {
    const char* path = argv[1];
    void* h = dlopen(path, RTLD_NOW | RTLD_GLOBAL);
    CHECK(h != nullptr, "nạp libonnxruntime.so bằng dlopen");
    if (h != nullptr) {
      CHECK(nano_ort_acquire(path, 28, &api, ver, sizeof ver) == NANO_ORT_OK,
            "lấy OrtApi API 28 -> OK");
      CHECK(api != nullptr, "OrtApi không NULL");
      printf("runtime version: %s\n", ver);
      CHECK(nano_ort_acquire(path, 9999, &api, nullptr, 0) ==
                NANO_ORT_ERR_API_UNAVAILABLE,
            "API version quá cao -> ERR_API_UNAVAILABLE");
      dlclose(h);
    }
  }
  printf("%s (%d lỗi)\n", failures ? "KHÔNG ĐẠT" : "ĐẠT", failures);
  return failures ? 1 : 0;
}
