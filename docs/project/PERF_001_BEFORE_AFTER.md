# PERF-001 / SIZE-001 / ABI-001 — ĐỐI CHIẾU TRƯỚC → SAU

Tài liệu này trả lời yêu cầu của HUB ở rà PR #422 (2027-01-02): *"đối chiếu rõ
trước → sau các chức năng, cửa vào, mặc định/cờ build, dữ liệu và cài đặt liên
quan; … Nếu có thay đổi/hạn chế phải báo cụ thể"*.

* **Trước** = `arena/01a0251e-in4up` (nền nhập vào).
* **Sau** = nhánh `arena/e563943a-in4up` (PR #422).
* Nguyên tắc: **không xoá/ẩn/đổi mặc định** của bất kỳ chức năng nào đang có.
  Mọi thay đổi người dùng nhìn thấy được liệt kê ở cột "Sau" + ghi rõ hạn chế.

> ⚠ Cột "Chứng cứ" chỉ ghi test **đã tồn tại trong cây**. Test `test/perf/*`
> **chưa được workflow nào chạy** (chờ HUB chép `tool/ci/perf_size_gates.yml`
> vào `.github/workflows/`) ⇒ hiện chỉ được `flutter analyze` biên dịch, chưa
> được thực thi. Không tính là "đã xanh".

---

## 1. Cửa vào & chức năng người dùng

| # | Khu vực | Cửa vào | Trước (251e) | Sau (nhánh này) | Đổi mặc định? | Chứng cứ |
|---|---|---|---|---|---|---|
| 1 | Danh sách ảnh Wordlist | Wordlist → chọn ảnh cho từ | `GridView` dựng **toàn bộ** ô (ảnh tĩnh + animation) một lần | `LazyGridPaging` + `SliverGrid`: chỉ dựng ô trong vùng nhìn + đệm, nạp theo trang | Không. Cùng số cột, cùng kích thước ô, cùng thứ tự, cùng chạm-để-chọn | `test/perf/lazy_grid_behavior_test.dart` (200 ô), `lazy_grid_guard_test.dart` |
| 2 | Cache ảnh | Mọi nơi dùng `ImageCache` | Hạn mức mặc định của Flutter (1000 ảnh / 100 MB) | 160 ảnh / 48 MB + `cacheWidth` theo khung hiển thị; nhả ảnh khi rời PDF/Web | Đổi **hạn mức bộ nhớ đệm** (không đổi UI). Ảnh lớn có thể nạp lại khi cuộn xa | `test/perf/image_cache_policy_test.dart` |
| 3 | Đọc file văn bản / LRC lớn | Tab Đọc → mở file | Parse LRC + chia dòng chạy **trên luồng UI** | ≥ 64 KB: chạy trong **isolate**; dưới ngưỡng: đường đồng bộ như cũ | Không. Kết quả parse giống hệt (test đối chiếu) | `test/perf/parse_isolate_equivalence_test.dart` |
| 4 | Nạp tài liệu chồng nhau | Mở file A rồi mở B (file/Web/PDF/Cabin/OCR/STT) trước khi A xong | A có thể **ghi đè** B (race) | Mỗi cửa vào mở một **thế hệ**; lượt cũ trả `false`, không ghi đè nội dung/path | Không đổi UI. Khác biệt chỉ ở tình huống chồng lượt (trước: sai nội dung, sau: đúng B) | `test/perf/text_provider_race_behavior_test.dart` (hành vi thật), `text_load_gate_test.dart` |
| 5 | Nhả model khi rảnh (PERF-001-B) | Settings → Hiệu năng & bộ nhớ | **Chưa có** | Có mục + công tắc mới nhưng **KHOÁ** (không bật được), `engineWiringEnabled = false`, không chạy Timer, pref cũ lưu `true` bị **bỏ qua** | Mục Settings là **mới**, không thay đổi gì đang có; chức năng nhả model **không hoạt động** ở bản này | `test/perf/model_idle_watchdog_test.dart` (ca TRƠ + `effectiveEnabled`) |
| 6 | Chẩn đoán bộ nhớ | Settings → Hiệu năng & bộ nhớ | **Chưa có** | Nút chẩn đoán **chỉ build debug** (`kReleaseMode`); bản release không tạo widget | Mới; release không bị ảnh hưởng (tree-shaken) | `test/perf/memory_diagnostics_guard_test.dart` |
| 7 | Chuỗi giao diện | 8 chuỗi mới của mục 5–6 | — | Thêm ở **3 nơi** (nguồn dùng + `tool/legacy_ui_english_overrides.json` + `generated_priority_native_pack.dart`) | Không tái cấu trúc catalog/ARB | `test/perf/memory_diagnostics_guard_test.dart` |

## 2. Cờ build / đóng gói (phần **chưa chứng minh**)

| # | Tệp | Trước | Sau | Trạng thái |
|---|---|---|---|---|
| 8 | `android/app/build.gradle.kts` | `ndk.abiFilters += "arm64-v8a"` (có sẵn), không có `packaging.jniLibs` | Thêm `packaging { jniLibs { excludes += lib/armeabi**, lib/armeabi-v7a**, lib/x86**, lib/x86_64**, lib/mips**, lib/mips64** } }` **chỉ khi** không có property `split-per-abi` | **HƯỚNG THỬ, CHƯA CHỨNG MINH.** Không có APK build từ nhánh này ⇒ **không** được nói "gói chỉ còn arm64". Nếu artifact vẫn còn ABI lạ thì khối này phải gỡ hoặc sửa tiếp — quyết định bằng số đo, không bằng suy luận |
| 9 | `.github/workflows/*` | như cũ | **Không sửa** (tệp nam châm) | Cổng ABI cho workflow phát hành nằm trong `tool/ci/README.md` để HUB chèn |
| 10 | `pubspec.yaml`, R8, GGML, ML Kit, asset, `versionCode` | như cũ | **Không đổi** | Ngoài phạm vi lát này (đã ghi ở `SIZE_AUDIT.md`) |

## 3. Dữ liệu / cài đặt được ghi

| Khoá / tệp | Trước | Sau |
|---|---|---|
| `SharedPreferences['perf_model_idle_unload_enabled']` | không có | **Mới**, chỉ đọc/ghi để giữ lựa chọn; khi `engineWiringEnabled = false` thì `effectiveEnabled()` luôn trả `false` ⇒ pref cũ `true` **không** bật lại watchdog |
| `last_text_path` (Hive `settings`) | ghi sau khi nạp file | **Không đổi**; nay chỉ ghi khi lượt nạp còn hiện hành (lượt cũ không ghi đè path) |
| Dữ liệu người dùng khác (từ vựng, lịch sử đọc, TTS…) | — | **Không chạm** |

## 4. Việc còn CHẶN (không suy đoán)

1. **ABI thật**: cần APK build từ nhánh này → `bash tool/apk_abi_guard.sh <apk>`
   (+ `--capture-baseline`). Chưa có ⇒ ghi **CHẶN**.
2. **Dung lượng thật**: `bash tool/apk_size_report.sh <apk>` trên cùng APK đó.
3. **Số RAM (M1–M6)**: chỉ đo trên máy thật theo `PERF_001_MEASUREMENT.md`;
   M4/M5 **không** áp dụng ở bản này (watchdog trơ).
4. **`test/perf/*` chưa chạy trên CI**: 7 tệp test mới chỉ được biên dịch.
