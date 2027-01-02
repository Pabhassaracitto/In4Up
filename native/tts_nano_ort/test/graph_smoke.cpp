// Smoke test đường tính trên 4 graph Nano thật (CI, HOST — không phải Android).
// Dùng: graph_smoke <lib.so> <NANO_DIR> <steps> [sway]
// Fixture xác định, KHÔNG phải giọng/phoneme thật: ids cố định, style/spk = 0,
// nhiễu LCG có seed. Chỉ kiểm: tên/dtype/shape chạy được, giá trị hữu hạn,
// WAV có phần tử và không toàn 0/NaN. Không kiểm chất lượng âm thanh.

#include <dlfcn.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include <string>
#include <vector>

#include "../nano_ort_session.h"

static int failures = 0;
#define CHECK(c, m) do { if (!(c)) { printf("FAIL: %s\n", m); failures++; } else printf("ok: %s\n", m); } while (0)

static bool all_finite(const std::vector<float>& v, size_t n) {
  for (size_t i = 0; i < n; ++i) if (!isfinite(v[i])) return false;
  return true;
}

int main(int argc, char** argv) {
  if (argc < 4) { printf("cần: <lib.so> <NANO_DIR> <steps> [sway]\n"); return 2; }
  const std::string dir = argv[2];
  const int steps = atoi(argv[3]);
  const float sway = argc > 4 ? static_cast<float>(atof(argv[4])) : 0.0f;
  CHECK(steps == 8 || steps == 16, "steps là 8 hoặc 16");


  // Nạp thư viện vào tiến trình trước; loader chỉ tra cứu với RTLD_NOLOAD.
  void* lib = dlopen(argv[1], RTLD_NOW | RTLD_GLOBAL);
  CHECK(lib != nullptr, "nạp libonnxruntime");
  const OrtApi* api = nullptr;
  NanoOrtHandle* h = nullptr;
  CHECK(nano_ort_acquire(argv[1], 28, &api, nullptr, 0, &h) == NANO_ORT_OK, "acquire API 28");

  NanoOrtSession *s_text = nullptr, *s_dur = nullptr, *s_ve = nullptr, *s_dec = nullptr;
  CHECK(nano_session_create(api, (dir + "/text_encoder.onnx").c_str(), &s_text) == NANO_ORT_OK, "tạo text_encoder");
  CHECK(nano_session_create(api, (dir + "/duration_predictor.onnx").c_str(), &s_dur) == NANO_ORT_OK, "tạo duration_predictor");
  CHECK(nano_session_create(api, (dir + "/vector_estimator.onnx").c_str(), &s_ve) == NANO_ORT_OK, "tạo vector_estimator");
  CHECK(nano_session_create(api, (dir + "/codec_decoder.onnx").c_str(), &s_dec) == NANO_ORT_OK, "tạo codec_decoder");

  const int64_t L = 8;          // số token cố định
  const int64_t T = 32;         // số khung cố định (không dùng log_seconds để chọn T)
  std::vector<int64_t> ids(L);
  for (int64_t i = 0; i < L; ++i) ids[i] = 1 + i;  // token ids cố định
  std::vector<float> style(50 * 256, 0.0f), spk(192, 0.0f);
  std::vector<uint8_t> mask(L, 1);
  std::vector<float> ctx(L * 256), log_s(1), x(144 * T), v(144 * T * 2 + 1024), wav(1 << 20);

  int64_t d_ids[2] = {1, L}, d_style[3] = {1, 50, 256}, d_ctx[3] = {1, L, 256};
  int64_t d_mask[2] = {1, L}, d_spk[2] = {1, 192}, d_x[3] = {1, 144, T};
  int64_t d_t[1] = {1};

  NanoOrtInput tin[2] = {{"ids", ids.data(), NANO_DT_INT64, d_ids, 2, (size_t)L},
                         {"style", style.data(), NANO_DT_FLOAT, d_style, 3, style.size()}};
  NanoOrtOutput tout = {"ctx", ctx.data(), ctx.size(), 0};
  CHECK(nano_session_run(s_text, tin, 2, &tout, 1) == NANO_ORT_OK, "text_encoder chạy");
  CHECK(tout.written == ctx.size() && all_finite(ctx, ctx.size()), "ctx hữu hạn, đủ kích thước");

  NanoOrtInput din[3] = {{"ctx", ctx.data(), NANO_DT_FLOAT, d_ctx, 3, ctx.size()},
                         {"ctx_mask", mask.data(), NANO_DT_BOOL, d_mask, 2, (size_t)L},
                         {"spk", spk.data(), NANO_DT_FLOAT, d_spk, 2, spk.size()}};
  NanoOrtOutput dout = {"log_seconds", log_s.data(), 1, 0};
  CHECK(nano_session_run(s_dur, din, 3, &dout, 1) == NANO_ORT_OK, "duration_predictor chạy (log_seconds)");
  CHECK(dout.written == 1 && isfinite(log_s[0]), "log_seconds hữu hạn");

  // Nhiễu LCG xác định cho x ban đầu.
  uint32_t seed = 12345u;
  for (size_t i = 0; i < x.size(); ++i) {
    seed = seed * 1664525u + 1013904223u;
    x[i] = (static_cast<float>(seed >> 8) / 16777216.0f) * 2.0f - 1.0f;
  }

  // Lịch Euler như mã tham chiếu: tg = u + sway*(cos(pi/2*u) - 1 + u).
  bool loop_ok = true;
  for (int i = 0; i < steps && loop_ok; ++i) {
    double u0 = (double)i / steps, u1 = (double)(i + 1) / steps;
    double t0 = u0 + sway * (cos(M_PI / 2 * u0) - 1 + u0);
    double t1 = u1 + sway * (cos(M_PI / 2 * u1) - 1 + u1);
    float t = static_cast<float>(t0);
    NanoOrtInput vin[6] = {{"x", x.data(), NANO_DT_FLOAT, d_x, 3, x.size()},
                           {"t", &t, NANO_DT_FLOAT, d_t, 1, 1},
                           {"ctx", ctx.data(), NANO_DT_FLOAT, d_ctx, 3, ctx.size()},
                           {"ctx_mask", mask.data(), NANO_DT_BOOL, d_mask, 2, (size_t)L},
                           {"spk", spk.data(), NANO_DT_FLOAT, d_spk, 2, spk.size()},
                           {"style", style.data(), NANO_DT_FLOAT, d_style, 3, style.size()}};
    NanoOrtOutput vout = {"v", v.data(), v.size(), 0};
    if (nano_session_run(s_ve, vin, 6, &vout, 1) != NANO_ORT_OK ||
        vout.written != x.size()) {
      loop_ok = false;
      break;
    }
    float dt = static_cast<float>(t1 - t0);
    for (size_t k = 0; k < x.size(); ++k) x[k] += dt * v[k];
  }
  CHECK(loop_ok, "vòng Euler vector_estimator chạy đủ (shape v = shape x)");
  CHECK(all_finite(x, x.size()), "x sau vòng Euler hữu hạn");

  NanoOrtInput xin = {"x", x.data(), NANO_DT_FLOAT, d_x, 3, x.size()};
  NanoOrtOutput wout = {"wav", wav.data(), wav.size(), 0};
  CHECK(nano_session_run(s_dec, &xin, 1, &wout, 1) == NANO_ORT_OK, "codec_decoder chạy");
  size_t nonzero = 0;
  for (size_t i = 0; i < wout.written; ++i) if (wav[i] != 0.0f) nonzero++;
  CHECK(wout.written > 0 && all_finite(wav, wout.written) && nonzero > 0,
        "WAV không rỗng, hữu hạn, không toàn 0");
  printf("wav phần tử: %zu, khác 0: %zu\n", wout.written, nonzero);

  nano_session_destroy(s_text); nano_session_destroy(s_dur);
  nano_session_destroy(s_ve); nano_session_destroy(s_dec);
  nano_ort_release(h);
  if (lib) dlclose(lib);
  printf("%s (%d lỗi)\n", failures ? "KHÔNG ĐẠT" : "ĐẠT", failures);
  return failures ? 1 : 0;
}
