// Kiểm thử session trên host với model tổng hợp (không phải graph Nano).
//   tiny.onnx : y = x + x                      (FLOAT)
//   typed.onnx: y = ids*mask + x               (INT64 + BOOL + FLOAT)
// Dùng: session_test <lib.so> <tiny.onnx> <typed.onnx>
#include <dlfcn.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

#include "../nano_ort_session.h"

static int failures = 0;
#define CHECK(c, m) do { if (!(c)) { printf("FAIL: %s\n", m); failures++; } else printf("ok: %s\n", m); } while (0)

int main(int argc, char** argv) {
  if (argc < 4) { printf("cần: <lib.so> <tiny.onnx> <typed.onnx>\n"); return 2; }
  void* owner = dlopen(argv[1], RTLD_NOW | RTLD_GLOBAL);
  CHECK(owner != nullptr, "nạp runtime");
  const OrtApi* api = nullptr;
  NanoOrtHandle* h = nullptr;
  CHECK(nano_ort_acquire(argv[1], 28, &api, nullptr, 0, &h) == NANO_ORT_OK, "acquire API 28");

  // --- FLOAT ---
  NanoOrtSession* s = nullptr;
  CHECK(nano_session_create(api, argv[2], &s) == NANO_ORT_OK, "tạo session tiny.onnx");
  float x[4] = {1, 2, 3, 4};
  int64_t dims[2] = {1, 4};
  NanoOrtInput in = {"x", x, NANO_DT_FLOAT, dims, 2, 4};
  float y[4] = {0, 0, 0, 0};
  NanoOrtOutput out = {"y", y, 4, 0};
  CHECK(nano_session_run(s, &in, 1, &out, 1) == NANO_ORT_OK, "chạy FLOAT");
  CHECK(out.written == 4 && y[0] == 2 && y[1] == 4 && y[2] == 6 && y[3] == 8,
        "FLOAT đầu ra đúng [2,4,6,8]");
  NanoOrtInput bad = {"x", x, NANO_DT_FLOAT, dims, 2, 3};
  CHECK(nano_session_run(s, &bad, 1, &out, 1) == NANO_ORT_ERR_ARG,
        "element_count sai -> ERR_ARG");
  NanoOrtInput wrong_dtype = {"x", x, NANO_DT_INT64, dims, 2, 4};
  CHECK(nano_session_run(s, &wrong_dtype, 1, &out, 1) == NANO_ORT_ERR_ARG,
        "sai dtype (INT64 cho x FLOAT) -> ERR_ARG (ORT từ chối)");
  float tiny[2];
  NanoOrtOutput small = {"y", tiny, 2, 0};
  CHECK(nano_session_run(s, &in, 1, &small, 1) == NANO_ORT_ERR_ARG,
        "buffer đầu ra nhỏ -> ERR_ARG");
  nano_session_destroy(s);

  // --- INT64 + BOOL + FLOAT ---
  NanoOrtSession* t = nullptr;
  CHECK(nano_session_create(api, argv[3], &t) == NANO_ORT_OK, "tạo session typed.onnx");
  int64_t ids[3] = {5, 7, 9};
  uint8_t mask[3] = {1, 0, 1};
  float xf[3] = {0.5f, 0.25f, -1.0f};
  int64_t d3[2] = {1, 3};
  NanoOrtInput tin[3] = {
      {"ids", ids, NANO_DT_INT64, d3, 2, 3},
      {"mask", mask, NANO_DT_BOOL, d3, 2, 3},
      {"x", xf, NANO_DT_FLOAT, d3, 2, 3},
  };
  float ty[3] = {0, 0, 0};
  NanoOrtOutput tout = {"y", ty, 3, 0};
  CHECK(nano_session_run(t, tin, 3, &tout, 1) == NANO_ORT_OK, "chạy INT64+BOOL+FLOAT");
  // y = ids*mask + x = [5*1+0.5, 7*0+0.25, 9*1-1] = [5.5, 0.25, 8]
  CHECK(tout.written == 3 && ty[0] == 5.5f && ty[1] == 0.25f && ty[2] == 8.0f,
        "đầu ra typed đúng [5.5,0.25,8]");
  uint8_t bad_mask[3] = {2, 0, 1};  // không hợp lệ cho BOOL
  NanoOrtInput bin[3] = {tin[0], {"mask", bad_mask, NANO_DT_BOOL, d3, 2, 3}, tin[2]};
  CHECK(nano_session_run(t, bin, 3, &tout, 1) == NANO_ORT_ERR_ARG,
        "BOOL giá trị 2 -> ERR_ARG (wrapper kiểm 0/1)");
  // Tràn số: dims rất lớn so với element_count khai báo -> bị chặn trước khi gọi ORT.
  int64_t huge[2] = {INT64_MAX, 2};
  NanoOrtInput overflow_in = {"ids", ids, NANO_DT_INT64, huge, 2, 3};
  CHECK(nano_session_run(t, &overflow_in, 1, &tout, 1) == NANO_ORT_ERR_ARG,
        "dims tràn số -> ERR_ARG");
  nano_session_destroy(t);
  nano_session_destroy(nullptr);
  nano_ort_release(h);
  if (owner) dlclose(owner);
  printf("%s (%d lỗi)\n", failures ? "KHÔNG ĐẠT" : "ĐẠT", failures);
  return failures ? 1 : 0;
}
