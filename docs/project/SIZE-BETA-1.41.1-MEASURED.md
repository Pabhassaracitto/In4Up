# SIZE-001 — đo APK beta 1.41.1-beta.1 thực tế

## Phạm vi và bằng chứng

APK phát hành `in4up-Android-arm64-v8a-1.41.1-beta.1-dcdd4.apk`, build từ commit `dcdd448fc1a2703b0c07325f0feeb67a0e3aa184`, dung lượng **211.813.529 byte** (202,00 MiB). SHA-256 do GitHub release ghi: `2f9fdc7cc52b672ac7dd9f93c3c0eb6b5bf3c73bd49cd150e53fb8edaee96bea`. CI đã tải APK từ release, kiểm checksum với `SHA256SUMS.txt` và đọc ZIP: [kết quả đo](https://github.com/Pabhassaracitto/In4Up/actions/runs/53171030519). Phần tệp nén không bao gồm mọi header, alignment, metadata hoặc chữ ký APK, nên các hàng không cộng chính xác tới kích thước tệp.

## Kết quả byte đã nén trong APK

| Nhóm | Byte nén | MiB nén | Byte giải nén |
|---|---:|---:|---:|
| `lib/<abi>/` | 188.297.562 | 179,57 | 417.977.912 |
| Dart/Flutter assets | 9.072.015 | 8,65 | 19.267.651 |
| Assets khác | 2.885.467 | 2,75 | 3.837.877 |
| `classes*.dex` | 10.242.314 | 9,77 | 27.944.968 |
| `res/` | 395.888 | 0,38 | 600.530 |
| Mục khác trong ZIP | 785.937 | 0,75 | 1.129.317 |

Thư viện native chiếm khoảng **88,9% kích thước tệp APK** theo tổng kích thước nén của các entry, không đồng nghĩa bộ nhớ RAM. Asset trong cây mã không đại diện cho toàn bộ asset do Flutter/plugin sinh khi build.

## Phát hiện: tên arm64 nhưng chứa ba ABI

| ABI | Entry | Byte nén | MiB nén |
|---|---:|---:|---:|
| `arm64-v8a` | 32 | 71.973.632 | 68,64 |
| `armeabi-v7a` | 33 | 65.039.878 | 62,03 |
| `x86_64` | 25 | 51.284.052 | 48,91 |

Hai ABI ngoài arm64 cộng **116.323.930 byte ≈ 110,94 MiB nén**. Nếu loại chính xác các entry đó trong một **build mới đúng cách**, đây là dư địa thô, không phải cam kết mức giảm cuối: layout, alignment, ký và dependency có thể thay đổi. Phép trừ số học ra khoảng 91,07 MiB là ước tính, **không phải APK đã build hay kiểm**.

Dù Gradle có `abiFilters += "arm64-v8a"` và lệnh Flutter có `--target-platform android-arm64`, artifact thực tế vẫn có `armeabi-v7a` và `x86_64`. Cần điều tra đầu ra Gradle/Flutter và các plugin/AAR; chưa xác định nguyên nhân cụ thể. Sự tồn tại một số `.so` cho ABI khác không chứng minh APK chạy được trên ABI đó. **Không chỉ đổi tên, không tự sửa ZIP APK đã ký.**

Native lớn theo byte nén gồm `libapp.so` arm64 13.375.916, `libavcodec.so` x86_64 11.587.535, `libavcodec_neon.so` armeabi-v7a 11.205.944, `libavcodec.so` arm64 11.084.947, `libavcodec.so` armeabi-v7a 10.525.116, tiếp theo ONNX Runtime và ML Kit translation. Không có bằng chứng từ phép đo này để kết luận llama/ggml là phần lớn nhất.

## Đề xuất

1. Sửa pipeline tạo **APK arm64 thật**, thêm kiểm sau build: ZIP chỉ có `lib/arm64-v8a/` và các thư viện arm64 bắt buộc, kiểm `aapt`/`apksigner`, version/package, chữ ký nâng cấp, 16 KB alignment và native VieNeu như cổng đang có. Build beta mới và QA thực tế trước công bố; không ghi đè beta đã phát hành. Thử PDF, nghe/ffmpeg, ML Kit, ONNX, TTS, AI và đăng nhập trên thiết bị arm64. Nếu cần hỗ trợ 32-bit/emulator, đó là quyết định phân phối và cần APK riêng + build/test đầy đủ.
2. Sau khi có baseline 1 ABI, đo lại. Chỉ khi đó mới đánh giá `--split-debug-info`, R8/resource shrinking, ggml, hoặc tách asset. Không hứa `--split-debug-info` giảm bao nhiêu/không có rủi ro; lưu symbols và thử crash reporting. R8 cần kiểm keep rules và hành vi Firebase/ML Kit/native.
3. `tool/apk_size_report.sh` ở nhánh PERF là công cụ hữu ích, nhưng phần chữ in sẵn kết luận “đã làm chỉ arm64” cần sửa: nên rút kết luận theo ABI đọc từ APK. Tên tệp không chứng minh nội dung.

Đây chỉ là đo kích thước của **beta công khai**, không phải số đo của APK build từ nhánh PERF; không phải đo tốc độ, jank hay RAM.
