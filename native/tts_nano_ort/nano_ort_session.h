// VieNeu Nano — lớp session mỏng trên ORT C API đã lấy qua nano_ort_acquire.
// Hỗ trợ đầu vào FLOAT, INT64, BOOL (dữ liệu BOOL là 1 byte/phần tử, 0 hoặc 1).
// Đầu ra: FLOAT. Tên và dtype do người gọi cung cấp; không tải file.
#ifndef NANO_ORT_SESSION_H_
#define NANO_ORT_SESSION_H_

#include <stddef.h>
#include <stdint.h>

#include "nano_ort_loader.h"

#ifdef __cplusplus
extern "C" {
#endif

typedef struct NanoOrtSession NanoOrtSession;

typedef enum {
  NANO_DT_FLOAT = 1,  // float32
  NANO_DT_INT64 = 2,  // int64
  NANO_DT_BOOL = 3    // bool, 1 byte mỗi phần tử
} NanoOrtDtype;

typedef struct {
  const char* name;
  const void* data;       // kiểu phụ thuộc dtype
  NanoOrtDtype dtype;
  const int64_t* dims;
  size_t rank;
  size_t element_count;   // phải khớp tích các dims
} NanoOrtInput;

typedef struct {
  const char* name;
  float* buffer;          // người gọi cấp phát, float32
  size_t capacity;        // số phần tử tối đa của buffer
  size_t written;         // đầu ra: số phần tử đã ghi
} NanoOrtOutput;

// Tạo session từ đường dẫn tệp .onnx. api lấy từ nano_ort_acquire (còn sống).
NanoOrtStatus nano_session_create(const OrtApi* api, const char* model_path,
                                  NanoOrtSession** out);

// Chạy một lần. OK khi thành công; ERR_ARG khi sai tham số, dtype, kích thước hoặc ORT lỗi.
NanoOrtStatus nano_session_run(NanoOrtSession* s, const NanoOrtInput* inputs,
                               size_t n_inputs, NanoOrtOutput* outputs,
                               size_t n_outputs);

void nano_session_destroy(NanoOrtSession* s);

#ifdef __cplusplus
}
#endif

#endif  // NANO_ORT_SESSION_H_
