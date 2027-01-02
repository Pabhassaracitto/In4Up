// VieNeu Nano — cầu nối lấy OrtApi từ libonnxruntime.so đã được nạp sẵn.
// Không nạp lại thư viện, không tải file. Chỉ tra cứu OrtGetApiBase trên
// thư viện đã có trong tiến trình (dlopen với RTLD_NOLOAD).
// Vòng đời: mỗi lần acquire thành công giữ thêm một tham chiếu dlopen; phải gọi
// nano_ort_release đúng một lần cho mỗi handle. Sau release, con trỏ OrtApi
// không còn được dùng.
#ifndef NANO_ORT_LOADER_H_
#define NANO_ORT_LOADER_H_

#include <stddef.h>

#include "third_party/onnxruntime/onnxruntime_c_api.h"

#ifdef __cplusplus
extern "C" {
#endif

typedef struct NanoOrtHandle NanoOrtHandle;

typedef enum {
  NANO_ORT_OK = 0,
  NANO_ORT_ERR_ARG = 1,            // tham số không hợp lệ
  NANO_ORT_ERR_LIB_NOT_LOADED = 2, // thư viện chưa được nạp trong tiến trình
  NANO_ORT_ERR_NO_SYMBOL = 3,      // không có OrtGetApiBase
  NANO_ORT_ERR_API_UNAVAILABLE = 4 // runtime không hỗ trợ api_version yêu cầu
} NanoOrtStatus;

// soname: tên hoặc đường dẫn đã dùng để nạp thư viện (ví dụ "libonnxruntime.so").
// api_version: phiên bản API cần (ORT_API_VERSION của header đã ghim, hiện 28).
// out_api, out_handle: nhận OrtApi và handle khi NANO_ORT_OK.
// version_buf/version_len: nhận chuỗi phiên bản runtime (có thể NULL).
NanoOrtStatus nano_ort_acquire(const char* soname, unsigned int api_version,
                               const OrtApi** out_api, char* version_buf,
                               size_t version_len, NanoOrtHandle** out_handle);

// Giải phóng tham chiếu giữ bởi nano_ort_acquire. NULL được bỏ qua.
void nano_ort_release(NanoOrtHandle* handle);

#ifdef __cplusplus
}
#endif

#endif  // NANO_ORT_LOADER_H_
