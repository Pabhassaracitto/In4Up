# VieNeu Nano — cầu nối ORT C API (chuẩn bị, chưa tích hợp app)

- `nano_ort_loader.{h,cpp}`: lấy `OrtApi` từ `libonnxruntime.so` đã nạp sẵn trong tiến trình (`dlopen` với `RTLD_NOLOAD`, rồi `OrtGetApiBase`). Không nạp lại, không tải file. Mỗi lần acquire thành công giữ một tham chiếu; phải gọi `nano_ort_release` đúng một lần.
- `third_party/onnxruntime/`: header ORT C API **v1.28.2** (tag `microsoft/onnxruntime`, `ORT_API_VERSION 28`) và `LICENSE` (MIT). Mỗi tệp khớp Git blob ID ghim:
  - `onnxruntime_c_api.h` `7a29ec34d5808db9921ac713c07896f3743e9050`
  - `onnxruntime_error_code.h` `732fcd7a82eaa0208c7c97aa5f2fb2b0c694456f`
  - `onnxruntime_ep_c_api.h` `f8329d4e8dc6170afdb28497c42871debaa38ef0`
  - `onnxruntime_ep_device_ep_metadata_keys.h` `cc83b7bca50c57e36aa466a0b940619fd4ce9261`
  - `LICENSE` `48bc6bb4996ac924359e8e28b9ae88970e5ed3fc`
- `test/loader_test.cpp`: kiểm thử trên host (Linux), không phải Android.

## Đã chạy (host)

```
g++ -std=c++17 -Wall -Wextra -o loader_test nano_ort_loader.cpp test/loader_test.cpp -ldl
./loader_test                                   # đường lỗi: ĐẠT
./loader_test /path/libonnxruntime.so.1.28.0    # với ORT 1.28.0 từ PyPI: ĐẠT (gồm owner đóng handle trước khi gọi API, acquire/release lần 2), version 1.28.0
```

## Chưa kiểm

- Chạy trên Android thật: `dlopen(RTLD_NOLOAD)` với soname `libonnxruntime.so` trong namespace của app chưa được kiểm.
- Runtime trong APK (Sherpa 1.13.8, ORT 1.28.2 theo tài liệu) chưa được gọi GetApi trên thiết bị.
- Lõi Nano chưa dùng cầu nối. Không có synth, không có RTF.
- Binary ORT test là 1.28.0 (PyPI), không phải 1.28.2.

## Session (lớp trên cầu nối)

- `nano_ort_session.{h,cpp}`: tạo session từ `.onnx`, chạy với tensor float32 có tên, kiểm kích thước, giải phóng đầy đủ.
- `test/session_test.cpp`: model tổng hợp `y = x + x` (không phải graph Nano), chạy với ORT 1.28.0 từ PyPI.
- Đã chạy (host): `-Wall -Wextra -Werror` sạch; ĐẠT 0 lỗi (đầu ra đúng, sai kích thước và buffer nhỏ báo lỗi đúng).
- AddressSanitizer: báo 80 byte rò, cấp phát bằng `operator new` bên trong thư viện ORT (không symbol); các cấp phát của mã này dùng `calloc`/`malloc` và không nằm trong báo cáo. Chưa xác định nguyên nhân cụ thể trong ORT.
