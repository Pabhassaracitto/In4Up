// Kiểm thử trên host (không phải Android). Dùng:
//   loader_test                          -> chỉ kiểm đường lỗi
//   loader_test /path/libonnxruntime.so  -> thêm kiểm đường thành công và vòng đời
#include <dlfcn.h>
#include <stdio.h>
#include <string.h>

#include "../nano_ort_loader.h"

static int failures = 0;
#define CHECK(cond, msg)                         \
  do {                                           \
    if (!(cond)) {                               \
      printf("FAIL: %s\n", msg);                 \
      failures++;                                \
    } else {                                     \
      printf("ok: %s\n", msg);                   \
    }                                            \
  } while (0)

int main(int argc, char** argv) {
  const OrtApi* api = nullptr;
  NanoOrtHandle* h = nullptr;
  char ver[64] = {0};

  CHECK(nano_ort_acquire(nullptr, 28, &api, ver, sizeof ver, &h) ==
            NANO_ORT_ERR_ARG,
        "soname NULL -> ERR_ARG");
  CHECK(nano_ort_acquire("libonnxruntime.so", 0, &api, ver, sizeof ver, &h) ==
            NANO_ORT_ERR_ARG,
        "api_version 0 -> ERR_ARG");
  CHECK(nano_ort_acquire("/nonexistent/libnot_loaded.so", 28, &api, ver,
                         sizeof ver, &h) == NANO_ORT_ERR_LIB_NOT_LOADED,
        "thư viện chưa nạp -> ERR_LIB_NOT_LOADED");
  CHECK(api == nullptr && h == nullptr, "out_api/out_handle NULL khi lỗi");

  if (argc > 1) {
    const char* path = argv[1];
    // Owner nạp thư viện (giống System.loadLibrary trong app).
    void* owner = dlopen(path, RTLD_NOW | RTLD_GLOBAL);
    CHECK(owner != nullptr, "nạp libonnxruntime.so bằng dlopen");
    if (owner != nullptr) {
      CHECK(nano_ort_acquire(path, 28, &api, ver, sizeof ver, &h) ==
                NANO_ORT_OK,
            "lấy OrtApi API 28 -> OK");
      CHECK(api != nullptr && h != nullptr, "OrtApi và handle không NULL");
      printf("runtime version: %s\n", ver);

      // Owner đóng handle gốc TRƯỚC khi gọi API: cầu nối phải giữ thư viện.
      dlclose(owner);
      void* probe = dlopen(path, RTLD_NOW | RTLD_NOLOAD);
      CHECK(probe != nullptr,
            "owner đã đóng nhưng thư viện vẫn còn (cầu nối giữ)");
      if (probe != nullptr) dlclose(probe);
      if (api != nullptr) {
        OrtStatus* st = api->CreateStatus(ORT_FAIL, "probe");
        CHECK(st != nullptr, "OrtApi còn gọi được sau khi owner đóng");
        if (st != nullptr) {
          const char* msg = api->GetErrorMessage(st);
          CHECK(msg != nullptr && strcmp(msg, "probe") == 0,
                "GetErrorMessage trả đúng nội dung");
          api->ReleaseStatus(st);
        }
      }

      // Dùng biến riêng: không ghi đè h của lần acquire đầu (đang giữ tham chiếu).
      NanoOrtHandle* h_bad = reinterpret_cast<NanoOrtHandle*>(0x1);
      const OrtApi* api_bad = nullptr;
      CHECK(nano_ort_acquire(path, 9999, &api_bad, nullptr, 0, &h_bad) ==
                NANO_ORT_ERR_API_UNAVAILABLE,
            "API version quá cao -> ERR_API_UNAVAILABLE");
      CHECK(h_bad == nullptr && api_bad == nullptr,
            "handle và OrtApi NULL khi API không có");

      // Acquire lần 2, release lần 2; tham chiếu của lần 1 vẫn giữ thư viện.
      NanoOrtHandle* h2 = nullptr;
      const OrtApi* api2 = nullptr;
      CHECK(nano_ort_acquire(path, 28, &api2, nullptr, 0, &h2) == NANO_ORT_OK,
            "acquire lần 2 -> OK");
      nano_ort_release(h2);
      nano_ort_release(nullptr);  // phải an toàn
      void* still = dlopen(path, RTLD_NOW | RTLD_NOLOAD);
      CHECK(still != nullptr, "sau release lần 2 vẫn còn tham chiếu lần 1");
      if (still != nullptr) dlclose(still);
      CHECK(h != nullptr, "handle lần đầu còn hợp lệ trước khi release");
      nano_ort_release(h);
      h = nullptr;
      // Không kiểm "đã unload" ở đây: dlclose thực sự phụ thuộc refcount toàn
      // tiến trình và libc; chưa kiểm được đầy đủ trên host.
    }
  }
  printf("%s (%d lỗi)\n", failures ? "KHÔNG ĐẠT" : "ĐẠT", failures);
  return failures ? 1 : 0;
}
