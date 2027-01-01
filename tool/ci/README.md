# Bật CI cho module Knowledge (MVA Task 1)

Token GitHub App của agent KHÔNG có quyền `workflows` (không được tạo/sửa
file trong `.github/workflows/`). Workflow đã viết sẵn tại
`tool/ci/knowledge_tests.yml`.

## Cách bật (chọn 1)

1. **Bằng tay (1 lệnh):**
   ```
   git checkout arena/01a019bb-in4up
   cp tool/ci/knowledge_tests.yml .github/workflows/knowledge_tests.yml
   git add .github/workflows/knowledge_tests.yml
   git commit -m "ci: enable knowledge module tests"
   git push
   ```
   Sau đó mọi push vào `lib/knowledge/**` hoặc `test/knowledge/**`
   (kể cả của agent) sẽ tự chạy analyze + test.

2. **Cấp lại quyền cho GitHub App** (reconnect GitHub trong Arena với
   permission `workflows`) — agent sẽ tự đặt file và quản lý CI.

Workflow chạy: flutter 3.44.1 (khớp `build.yml`) → `flutter pub get`
→ `flutter analyze lib/knowledge test/knowledge`
→ `flutter test test/knowledge` (DoD Task 1).

## Bật CI rộng cho toàn app (app_analyze.yml)

`tool/ci/app_analyze.yml` — analyze TOÀN app (chỉ ERROR là fatal, info/
warning không làm đỏ — codebase legacy có nhiều info-lint lịch sử) +
chạy `test/locale_chrome_no_vietnamese_test.dart` (rule vàng #5: chrome
UI không tiếng Việt khi locale ≠ vi). Trigger: push `arena/**`/`main`
chạm `lib/**`, `test/**`, `pubspec.*`.

Cách bật (1 lệnh, do token GitHub App thiếu quyền `workflows` — bẫy 5.2):
```
cp tool/ci/app_analyze.yml .github/workflows/app_analyze.yml
git add .github/workflows/app_analyze.yml
git commit -m "ci: enable app-wide analyze + rule-5 locale test"
git push
```
Hoặc: reconnect GitHub trong Arena với permission `workflows` rồi agent
tự đặt.

---

# ABI-001 — cổng kiểm APK thật (chỉ arm64-v8a) + cổng PERF-001 vào CI

Bối cảnh (số đo, không phải phỏng đoán): APK beta `1.41.1-beta.1` build từ commit
`dcdd448f` (workflow `build_final_complete.yml`, run `53085090925`) **đã có**
`flutter build apk --release --flavor stable --target-platform android-arm64`
**và** `ndk { abiFilters += "arm64-v8a" }`, nhưng ZIP vẫn chứa
`armeabi-v7a` (65.039.878 B nén) + `x86_64` (51.284.052 B nén) — đo ở run
`53171030519`, ghi trong `docs/project/SIZE-BETA-1.41.1-MEASURED.md` trên 251e.

Nguyên nhân đã kiểm trong cây mã: `abiFilters`/`--target-platform` ràng buộc
phần NDK của app và lõi Flutter; `.so` nằm trong **AAR của plugin** vẫn được
đóng gói nguyên ABI, mà `android/app/build.gradle.kts` trước đây **không** có
`packagingOptions.jniLibs.excludes`. Trong `pubspec.lock` có 4 gói
`sherpa_onnx_android_arm64 / _armeabi / _x86 / _x86_64` (mỗi gói một ABI) cùng
`ffmpeg_kit_flutter_new`, `google_mlkit_*`, `pdfium_flutter`.

Đã sửa ở nhánh PERF: `android/app/build.gradle.kts` loại
`lib/{armeabi,armeabi-v7a,x86,x86_64,mips,mips64}/**` ở khâu ĐÓNG GÓI (giữ
nguyên nhánh `--split-per-abi`). Cổng kiểm: `tool/apk_abi_guard.sh`.

## 1. Bật cổng test PERF + tự kiểm cổng ABI (1 lệnh)

```bash
cp tool/ci/perf_size_gates.yml .github/workflows/perf_size_gates.yml
git add .github/workflows/perf_size_gates.yml
git commit -m "ci: bật cổng PERF-001 (test/perf) + ABI-001 (apk_abi_guard)"
git push
```

`test/perf/` từ trước tới nay **không chạy trên CI** (agent không được sửa
`.github/workflows/*`), nên 6 test ở đó — kể cả test HÀNH VI của lưới ảnh lười —
chưa ai chạy. Workflow này chỉ THÊM, không nới cổng nào.

## 2. Chèn cổng ABI vào workflow phát hành (2 workflow, 3 chỗ)

### 2.1 `.github/workflows/build_final_complete.yml` — ngay SAU bước `Verify APKs are signed`

```yaml
      # ABI-001 — cổng kiểm ARTIFACT (không kiểm cấu hình): chỉ arm64-v8a.
      - name: Verify APK is arm64-only (ABI-001)
        shell: bash
        run: |
          set -euo pipefail
          shopt -s nullglob
          apks=(build/app/outputs/flutter-apk/in4up-Android-*.apk)
          [ "${#apks[@]}" -eq 1 ] || { echo "::error::Expected exactly one APK"; exit 1; }
          bash tool/apk_abi_guard.sh "${apks[0]}" \
            --require lib/arm64-v8a/libflutter.so \
            --require lib/arm64-v8a/libapp.so
```

### 2.2 `.github/workflows/build.yml` — (a) sửa lệnh build, (b) chèn cổng

`Build Universal APK` hiện **không** có `--target-platform` ⇒ Flutter build cả
3 ABI (chậm, và mọi `.so` lõi engine cho 3 ABI đều được tạo). Thêm 1 cờ:

```diff
-          flutter build apk --release --flavor stable --android-skip-build-dependency-validation \
+          flutter build apk --release --flavor stable --target-platform android-arm64 --android-skip-build-dependency-validation \
```

Rồi chèn khối YAML như 2.1 ngay sau bước `Verify APKs are signed` của
`build.yml` (cùng nội dung).

### 2.3 Sau lần build xanh đầu tiên — ghim "thư viện arm64 bắt buộc"

```bash
bash tool/apk_abi_guard.sh <apk> --capture-baseline tool/apk_abi_baseline.txt
git add tool/apk_abi_baseline.txt && git commit -m "test(CI-BUILD-ABI-001): baseline thư viện arm64 bắt buộc"
```

Cổng **chỉ ghi baseline khi mọi kiểm bắt buộc đã ĐẠT** (atomic; không ghi đè
baseline cũ trừ `--force-capture`; APK lẫn ABI ⇒ exit 1 và không tạo tệp).
Chỉ ghi baseline từ bản build **đã** qua cổng chữ ký + checksum.
`--baseline <tệp>` thiếu/không đọc được/rỗng ⇒ **fail-closed (exit 2)**, không
bỏ qua âm thầm.

Từ đó cổng kiểm cả **thiếu thư viện** (không chỉ ABI). **Không tự sinh baseline
khi chưa có APK** — script in cảnh báo đúng như vậy (không bịa danh sách lib).

## 3. Chạy tay trên điện thoại / máy bất kỳ

```bash
bash tool/apk_abi_guard.sh --selftest        # 11 ca giả, ~2 giây
bash tool/apk_abi_guard.sh app.apk           # kiểm APK thật (có kiểm CRC payload .so)
bash tool/apk_size_report.sh app.apk         # nặng ở đâu + ABI đọc từ APK
```

Kiểm CRC đọc hết payload `lib/**` (APK ~200 MB ⇒ vài giây trên điện thoại);
`--skip-crc` chỉ dùng khi cần nhanh và biết mình đang bỏ qua kiểm gì.

Cổng **không** sửa APK: không đổi tên, không nén lại, không ký lại. Các cổng
sẵn có (`android_verify_apk_signed.sh`, kiểm checksum/versionCode) giữ nguyên.
