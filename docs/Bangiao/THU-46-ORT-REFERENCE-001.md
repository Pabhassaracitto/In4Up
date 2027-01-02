# THƯ-46 — ORT Android: kiểm nguồn tham khảo và APK beta

## Phạm vi

Đây là kiểm tệp trên CI, **không phải** quyết định tải thư viện thực thi trong ứng dụng, không xác nhận khả năng chạy Nano, không thay thế QA Android. Bản beta hiện có được phát hành qua GitHub ngoài Play; điều đó không tự động chấp thuận thiết kế tải `.so` từ mạng. Trước khi quyết định đường Play phải rà chính sách Play và nền tảng hiện hành; không giả định chỉ cần sideload thì mọi cơ chế nạp mã đều an toàn hoặc tương thích.

## AAR tham khảo 1.20.0

Phiên bản **1.20.0 là ứng viên đo kiểm**, chọn vì lõi Nano Kotlin cô lập hiện khai báo `com.microsoft.onnxruntime:onnxruntime:1.20.0` cho JVM. Chưa chọn phiên bản này làm thiết kế phát hành Android; chưa chứng minh tương thích với model, Android hoặc các thư viện trong app.

Nguồn chính chủ Maven Central: `https://repo.maven.apache.org/maven2/com/microsoft/onnxruntime/onnxruntime-android/1.20.0/onnxruntime-android-1.20.0.aar`.

[CI run 53178977015](https://github.com/Pabhassaracitto/In4Up/actions/runs/53178977015/job/164678086734) đã tải và kiểm ZIP/ELF, ghi các số đo:

| Thành phần | Byte | SHA-256 đo từ tệp |
|---|---:|---|
| AAR nguyên vẹn | 27.867.924 | `07a8f71ef890afed8c6087a56220e6d558a492804276ee2dd7cb7f6262242027` |
| `jni/arm64-v8a/libonnxruntime.so` | 17.571.160 | `52329b7c8e5fcd5c1aa88b01093215faaef362e3f3d0e374cb8b10d1e4704677` |
| `jni/arm64-v8a/libonnxruntime4j_jni.so` | 915.968 | `ac94a0df9d6f2e4eb2a18723807e4cb2e38b5a78bceb9c367bcbf84633171649` |

Cả hai thư viện arm64 trong AAR là ELF64 AArch64; `classes.jar` chứa `ai.onnxruntime.OrtEnvironment` và `OrtSession`. Không được giả định chỉ cần một file `.so`: phải xử lý Java/JNI và phụ thuộc native tương ứng theo thiết kế build đã chọn.

Workflow `VieNeu Nano — kiểm model ghim` kiểm lại AAR này và các hash đã đo ở trên. Các hash là **pin từ tệp được CI tải qua HTTPS từ Maven Central**, không phải chữ ký độc lập hay khẳng định upstream đã công bố SHA-256 đó. Kiểm tính toàn vẹn theo pin không tự xác minh đủ nguồn gốc, cấp phép hoặc an toàn chuỗi cung ứng. Không commit/upload AAR, thư viện, hay model.

## APK beta 1.41.1-beta.1

APK `dcdd448fc1a2703b0c07325f0feeb67a0e3aa184` có `lib/arm64-v8a/libonnxruntime.so`: **22.249.552 byte**, SHA-256 `7a2fb92eb67037837c3f0e428bd732fd0d05ced0546d9e740090c07573d8249a`. Trong đường dẫn arm64 của APK đó, phép kiểm chỉ tìm thấy một file `.so` có tên chứa `onnxruntime`.

### Đối chiếu nguồn Sherpa — đã kiểm bytes

- `pubspec.lock` tại commit beta khóa `sherpa_onnx` và `sherpa_onnx_android_arm64` **1.13.8**. CI tải archive Android arm64 1.13.8 từ pub.dev và kiểm SHA-256 archive `29db5572735afb1bc29f0f95ab160f7fb38b4b3f926f48e9113457fd740264f4` đúng lockfile.
- File trong archive `android/src/main/jniLibs/arm64-v8a/libonnxruntime.so`: **22.249.560 byte**, SHA-256 `33847ad43bffe204699fd4a27f7f3603452a8cdaf2f9a44983a0bc31ffcf2da1`. Tệp gốc không trùng byte APK; không được so hash thô rồi kết luận khác nguồn.
- [CI run 53181483862, job 164685994398](https://github.com/Pabhassaracitto/In4Up/actions/runs/53181483862/job/164685994398) dùng `llvm-strip --strip-unneeded` từ Android NDK **28.2.13676358**, đúng phiên bản khai báo trong Gradle bản beta. Kết quả strip **trùng byte và SHA-256 với file trong APK**; 4 ELF PT_LOAD cũng trùng metadata/nội dung khi bỏ qua ELF header. Đây là bằng chứng mạnh file APK tương ứng thư viện trong gói Sherpa đã khóa sau phép strip này; không khẳng định đã quan sát trực tiếp từng bước của build gốc.
- [CMake upstream tag `v1.13.8`, commit `11afbd009a7f8c08f4bcf2fc1b265d0df4670fbf`](https://github.com/k2-fsa/sherpa-onnx/blob/11afbd009a7f8c08f4bcf2fc1b265d0df4670fbf/cmake/onnxruntime-android-aarch64.cmake) tham chiếu gói ONNX Runtime **1.28.2**; cả hai file cũng chứa chuỗi `1.28.2`. Đây là bằng chứng phù hợp, **chưa phải** phép gọi `OrtGetApiBase()->GetVersionString()` từ chính runtime trên Android.
- File APK khác thư viện từ AAR 1.20.0 tham khảo. Chưa xác nhận tương thích C/Java API, JNI, khả năng nạp đồng thời, các dependency hoặc Nano; không suy byte khác là không tương thích, cũng không suy Nano dùng lại được. Chưa có thay đổi tích hợp app trong lượt kiểm này.

Cần kiểm API/JNI và bản quyền rồi thử build/tổng hợp thật trên Android trước khi chọn tái sử dụng, đóng gói thống nhất hay mô-đun phân phối. Không tự tải thêm runtime chỉ vì tên phiên bản khác.

## Model và việc còn lại

Sandbox agent có giới hạn mạng; đó không chứng minh người dùng hay runner CI bị chặn. Kiểm model chính chủ đã thành công ở [53178369426](https://github.com/Pabhassaracitto/In4Up/actions/runs/53178369426) trên một nhánh khác và [53083156863](https://github.com/Pabhassaracitto/In4Up/actions/runs/53083156863) trên PR cũ. Các run đó kiểm file pin, không chạy inference hay kiểm mạng của điện thoại. Model Nano vẫn là dữ liệu tách riêng, chỉ tải/import sau consent; Turbo giữ mặc định.

Chưa có installer/UI đầy đủ, chọn giọng và routing, tích hợp G2P/ORT, lifecycle/cache, synth Android thật, 16 bước, RTF hay kiểm chất lượng. Gộp QA vào beta chung sau khi tích hợp; không khẳng định các mục này đạt.
