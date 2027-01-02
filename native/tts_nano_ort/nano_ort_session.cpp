#include "nano_ort_session.h"

#include <limits.h>
#include <stdlib.h>
#include <string.h>

struct NanoOrtSession {
  const OrtApi* api;
  OrtEnv* env;
  OrtSessionOptions* opts;
  OrtSession* session;
  OrtMemoryInfo* mem;
};

// Trả true nếu có lỗi (status khác NULL); luôn giải phóng status.
static bool failed(const OrtApi* api, OrtStatus* st) {
  if (st == nullptr) return false;
  api->ReleaseStatus(st);
  return true;
}

static bool dtype_info(NanoOrtDtype dt, ONNXTensorElementDataType* ort_dt, size_t* size) {
  switch (dt) {
    case NANO_DT_FLOAT: *ort_dt = ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT; *size = sizeof(float); return true;
    case NANO_DT_INT64: *ort_dt = ONNX_TENSOR_ELEMENT_DATA_TYPE_INT64; *size = sizeof(int64_t); return true;
    case NANO_DT_BOOL:  *ort_dt = ONNX_TENSOR_ELEMENT_DATA_TYPE_BOOL; *size = sizeof(uint8_t); return true;
  }
  return false;
}

extern "C" NanoOrtStatus nano_session_create(const OrtApi* api,
                                             const char* model_path,
                                             NanoOrtSession** out) {
  if (api == nullptr || model_path == nullptr || out == nullptr) {
    return NANO_ORT_ERR_ARG;
  }
  *out = nullptr;
  NanoOrtSession* s = static_cast<NanoOrtSession*>(calloc(1, sizeof *s));
  if (s == nullptr) return NANO_ORT_ERR_ARG;
  s->api = api;
  bool bad = failed(api, api->CreateEnv(ORT_LOGGING_LEVEL_WARNING, "nano", &s->env)) ||
             failed(api, api->CreateSessionOptions(&s->opts)) ||
             failed(api, api->CreateCpuMemoryInfo(OrtArenaAllocator, OrtMemTypeDefault,
                                                  &s->mem)) ||
             failed(api, api->CreateSession(s->env, model_path, s->opts, &s->session));
  if (bad) {
    nano_session_destroy(s);
    return NANO_ORT_ERR_ARG;
  }
  *out = s;
  return NANO_ORT_OK;
}

extern "C" NanoOrtStatus nano_session_run(NanoOrtSession* s,
                                          const NanoOrtInput* inputs,
                                          size_t n_inputs,
                                          NanoOrtOutput* outputs,
                                          size_t n_outputs) {
  if (s == nullptr || s->session == nullptr || inputs == nullptr ||
      outputs == nullptr || n_inputs == 0 || n_outputs == 0 ||
      n_inputs > 16 || n_outputs > 16) {
    return NANO_ORT_ERR_ARG;
  }
  const OrtApi* api = s->api;
  OrtValue* in_vals[16] = {nullptr};
  const char* in_names[16] = {nullptr};
  const char* out_names[16] = {nullptr};
  OrtValue* out_vals[16] = {nullptr};
  NanoOrtStatus result = NANO_ORT_OK;

  for (size_t i = 0; i < n_inputs && result == NANO_ORT_OK; ++i) {
    const NanoOrtInput& in = inputs[i];
    ONNXTensorElementDataType ort_dt;
    size_t elem_size = 0;
    if (!dtype_info(in.dtype, &ort_dt, &elem_size) || in.name == nullptr ||
        in.data == nullptr || in.dims == nullptr || in.rank == 0 || in.rank > 8) {
      result = NANO_ORT_ERR_ARG;
      break;
    }
    // Tính số phần tử, kiểm tràn số.
    size_t count = 1;
    for (size_t d = 0; d < in.rank; ++d) {
      if (in.dims[d] <= 0) { result = NANO_ORT_ERR_ARG; break; }
      size_t dv = static_cast<size_t>(in.dims[d]);
      if (count > SIZE_MAX / dv) { result = NANO_ORT_ERR_ARG; break; }
      count *= dv;
    }
    if (result != NANO_ORT_OK || count != in.element_count ||
        count > SIZE_MAX / elem_size) {
      result = NANO_ORT_ERR_ARG;
      break;
    }
    if (in.dtype == NANO_DT_BOOL) {
      // BOOL phải là 0 hoặc 1; ORT không kiểm tra giá trị nên ta kiểm ở đây.
      const uint8_t* b = static_cast<const uint8_t*>(in.data);
      for (size_t k = 0; k < count; ++k) {
        if (b[k] > 1) { result = NANO_ORT_ERR_ARG; break; }
      }
      if (result != NANO_ORT_OK) break;
    }
    in_names[i] = in.name;
    // Không sao chép dữ liệu: buffer đầu vào phải sống đến khi Run xong.
    if (failed(api, api->CreateTensorWithDataAsOrtValue(
                        s->mem, const_cast<void*>(in.data), count * elem_size,
                        in.dims, in.rank, ort_dt, &in_vals[i]))) {
      result = NANO_ORT_ERR_ARG;
    }
  }
  for (size_t i = 0; i < n_outputs; ++i) out_names[i] = outputs[i].name;

  if (result == NANO_ORT_OK &&
      failed(api, api->Run(s->session, nullptr, in_names, in_vals, n_inputs,
                           out_names, n_outputs, out_vals))) {
    result = NANO_ORT_ERR_ARG;
  }
  for (size_t i = 0; i < n_outputs && result == NANO_ORT_OK; ++i) {
    if (outputs[i].name == nullptr || outputs[i].buffer == nullptr) {
      result = NANO_ORT_ERR_ARG;
      break;
    }
    void* data = nullptr;
    OrtTensorTypeAndShapeInfo* info = nullptr;
    size_t count = 0;
    ONNXTensorElementDataType out_dt;
    bool err = failed(api, api->GetTensorMutableData(out_vals[i], &data)) ||
               failed(api, api->GetTensorTypeAndShape(out_vals[i], &info)) ||
               failed(api, api->GetTensorShapeElementCount(info, &count)) ||
               failed(api, api->GetTensorElementType(info, &out_dt));
    if (info) api->ReleaseTensorTypeAndShapeInfo(info);
    if (err || out_dt != ONNX_TENSOR_ELEMENT_DATA_TYPE_FLOAT ||
        count > outputs[i].capacity) {
      result = NANO_ORT_ERR_ARG;
      break;
    }
    memcpy(outputs[i].buffer, data, count * sizeof(float));
    outputs[i].written = count;
  }
  for (size_t i = 0; i < n_inputs; ++i) if (in_vals[i]) api->ReleaseValue(in_vals[i]);
  for (size_t i = 0; i < n_outputs; ++i) if (out_vals[i]) api->ReleaseValue(out_vals[i]);
  return result;
}

extern "C" void nano_session_destroy(NanoOrtSession* s) {
  if (s == nullptr) return;
  const OrtApi* api = s->api;
  if (s->session) api->ReleaseSession(s->session);
  if (s->mem) api->ReleaseMemoryInfo(s->mem);
  if (s->opts) api->ReleaseSessionOptions(s->opts);
  if (s->env) api->ReleaseEnv(s->env);
  free(s);
}
