// Kiểm thử session trên host với model tổng hợp tiny.onnx (y = x + x).
// Không phải graph Nano. Dùng: session_test <lib.so> <tiny.onnx>
#include <dlfcn.h>
#include <stdio.h>
#include <string.h>

#include "../nano_ort_session.h"

static int failures = 0;
#define CHECK(c, m) do { if (!(c)) { printf("FAIL: %s\n", m); failures++; } else printf("ok: %s\n", m); } while (0)

int main(int argc, char** argv) {
  if (argc < 3) { printf("cần: <lib.so> <model.onnx>\n"); return 2; }
  void* owner = dlopen(argv[1], RTLD_NOW | RTLD_GLOBAL);
  CHECK(owner != nullptr, "nạp runtime");
  const OrtApi* api = nullptr;
  NanoOrtHandle* h = nullptr;
  CHECK(nano_ort_acquire(argv[1], 28, &api, nullptr, 0, &h) == NANO_ORT_OK, "acquire API 28");
  NanoOrtSession* s = nullptr;
  CHECK(nano_session_create(api, argv[2], &s) == NANO_ORT_OK, "tạo session từ tiny.onnx");
  float x[4] = {1, 2, 3, 4};
  int64_t dims[2] = {1, 4};
  NanoOrtInput in = {"x", x, dims, 2, 4};
  float y[4] = {0, 0, 0, 0};
  NanoOrtOutput out = {"y", y, 4, 0};
  CHECK(nano_session_run(s, &in, 1, &out, 1) == NANO_ORT_OK, "chạy session");
  CHECK(out.written == 4 && y[0] == 2 && y[1] == 4 && y[2] == 6 && y[3] == 8,
        "đầu ra đúng [2,4,6,8]");
  NanoOrtInput bad = {"x", x, dims, 2, 3};
  CHECK(nano_session_run(s, &bad, 1, &out, 1) == NANO_ORT_ERR_ARG,
        "element_count sai -> ERR_ARG");
  float tiny[2];
  NanoOrtOutput small = {"y", tiny, 2, 0};
  CHECK(nano_session_run(s, &in, 1, &small, 1) == NANO_ORT_ERR_ARG,
        "buffer đầu ra nhỏ -> ERR_ARG");
  nano_session_destroy(s);
  nano_session_destroy(nullptr);
  nano_ort_release(h);
  if (owner) dlclose(owner);
  printf("%s (%d lỗi)\n", failures ? "KHÔNG ĐẠT" : "ĐẠT", failures);
  return failures ? 1 : 0;
}
