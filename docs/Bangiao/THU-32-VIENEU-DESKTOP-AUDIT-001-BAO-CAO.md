# BÁO CÁO THƯ 32 — `VIENEU-DESKTOP-AUDIT-001`: VieNeu Windows/Linux báo thiếu engine

> CẤP VIỆC: `VIENEU-DESKTOP-AUDIT-001`
> Nhánh: `arena/be423b02-in4up` · PR: **#383** · Base: `c13c6f9` (tip gate)
> Ngày: 2026-12-23 · Agent: Arena session be423b02
> Điều phối: KHÔNG đụng file của lane THƯ-26 (PR #377: `pdf_text_extractor`,
> `app_analyze.yml`, `README*`, 2 test pdf) — đã đối chiếu danh sách file PR.

## 1. Tóm tắt cho Owner (đọc trước)

**Kết luận ngắn:**

1. **Không khẳng định được bản nào của Owner bị lỗi** — cần Owner xác nhận
   (xem §6). 1.40.7 chỉ có APK Android; **bản Windows gần nhất còn phát hành
   là 1.40.0-Beta** (ZIP có 3 DLL VieNeu theo kiểm của HUB), bản Windows mới
   nhất kế đó là 1.39.0-Beta (cũng có ZIP). **Linux 1.40.2-Beta không đóng
   gói engine — đúng thiết kế, KHÔNG phải hồi quy** (xem §3).
2. **Câu báo cũ "Bản cài này chưa kèm engine (libvieneu_tts)" không còn
   nguồn phát ra trong code** ở tag 1.39.0/1.40.0 — chỉ còn trong file dịch
   legacy. Code 2 tag đó đã có 2 câu riêng: "bản cài thiếu/hỏng — cài lại"
   (nền tảng CÓ đóng gói) vs "chưa hỗ trợ trên nền tảng này" (Linux/iOS).
3. **Khoảng trống THẬT đã vá trong PR này:** loader nuốt mọi lỗi thành
   `false`/`null` ⇒ thiếu file, thiếu DLL phụ thuộc (VC++ redist), sai
   kiến trúc, thiếu export đều hiện CÙNG một câu. Nay phân biệt đủ 4 lớp
   (thiếu file · phụ thuộc · kiến trúc · khởi tạo), câu chi tiết đi kèm
   thông báo, CI nạp thử DLL thật thay vì chỉ grep tên file (§4).
4. **Chưa kiểm chạy/nghe trên máy Windows/Linux thật** — sandbox không có
   desktop OS đó; CI nạp thử LoadLibrary là bằng chứng trên runner, KHÔNG
   phải trên máy Owner. Không tuyên bố "đã chạy được".

## 2. Ma trận bản phát hành (đo qua GitHub API 2026-12-23)

| Release | Android | Windows ZIP | Linux tar.gz | Ghi chú |
|---|---|---|---|---|
| `1.40.7-beta` | ✅ APK | ❌ không có | ❌ không có | đúng như thư nói: chỉ APK |
| `1.40.6-beta` | ✅ | ❌ | ✅ | |
| `1.40.2-Beta` | ✅ | ❌ | ✅ | Linux **không có tên thư viện VieNeu** (HUB, run `51417915885`) |
| `1.40.1-Beta` | ✅ | ❌ | ✅ | |
| `1.40.0-Beta` | ✅ | ✅ + `SHA256SUMS.txt` | ✅ | ZIP **có** `vieneu_tts.dll`, `audiocpp.dll`, `sea_g2p_rs.dll` (HUB); Windows job tag này **qua verify** (HUB: run `48730449497`) |
| `1.39.0-Beta` | ✅ | ✅ + `SHA256SUMS.txt` | ✅ | tag có bước verify trong workflow; check-run **Build Windows App: success** (run `48468333626`) |

- **Bản Windows 1.40.x còn ZIP: chỉ 1.40.0-Beta.** 1.40.1 → 1.40.7 không
  phát hành ZIP Windows (job không chạy/ bị bỏ — cần HUB xác nhận lý do).
- 13 tag `v*` cũ (v1.1…v1.4.0) còn trên repo — thời kỳ trước VieNeu.
- **Không tải được ZIP trong sandbox** (redirect sang
  `release-assets.githubusercontent.com`, ngoài allowlist) ⇒ phần "nội dung
  ZIP" của báo cáo này dựa trên bằng chứng CI của HUB, không tự kiểm lại.

## 3. Vì sao Linux "thiếu engine" KHÔNG phải hồi quy (đo code)

- `VieneuTtsCore.engineShipsOnThisPlatform` = `Platform.isAndroid ||
  Platform.isWindows` — **Linux không nằm trong danh sách đóng gói**.
- Workflow `build_final_complete.yml` job `build-linux`: **không có bước
  dựng VieNeu** (khác job Windows có `build_vieneu_windows.ps1` + verify).
- Tag 1.39.0/1.40.0/1.40.2 đều đã có câu riêng
  `kVieneuEngineUnsupportedPlatform` ("chưa hỗ trợ trên nền tảng này — dùng
  Piper hoặc Edge") phân biệt với `kVieneuEngineMissingFromInstall`.
- ⇒ Người dùng Linux thấy thông báo "chưa hỗ trợ" là **đúng sự thật**;
  việc nạp engine cho Linux là **tính năng mới** — thư yêu cầu KHÔNG tự
  triển khai trong đợt này. Phương án để HUB/Owner chốt (§6).

## 4. Đã sửa trong PR (phần chứng minh được)

### 4.1 Loader phân loại 4 lớp lỗi (Dart)

| File | Đổi |
|---|---|
| `packages/in4up_stt/lib/tts/vieneu_tts_paths.dart` | thêm `VieneuNativeLibraryIssue` (missingFile / missingDependency / wrongArchitecture / missingExport / loadFailed), hàm thuần `classifyVieneuLibraryOpenError(fileExists, osError)` (nhận diện thông điệp Windows error 126/193/127 và dlerror Linux), `vieneuNativeLibraryIssueDetail()` sinh câu chi tiết; `classifyVieneuNativeLoadError` nay nhận lỗi nạp THƯ VIỆN → `noNativeLibrary` (trước đây rơi hết vào `engineLoadFailed`) |
| `packages/in4up_stt/lib/tts/vieneu_tts_core.dart` | `_probeNativeLibrary` phân loại + giữ `nativeLibraryIssue`/`nativeLibraryIssueDetail`; thử nạp cả tên trần lẫn cạnh `Platform.resolvedExecutable` (Linux: `dlopen` tên trần không tìm cạnh exe); `StateError "not bundled"` và lỗi worker kèm chi tiết phân loại |
| `lib/features/tts/engines/vieneu_tts_engine.dart` | `VieneuEngineProbe` mang `nativeIssue` + `nativeIssueDetail`; nhánh thiếu thư viện trong `init` ghi `_lastInitError` = chi tiết; nhánh catch truyền đúng `engineShipsOnPlatform` |
| `lib/features/tts/tts_service.dart` | `ensureVieneuWorkerReady` ném ngoại lệ kèm `detail: probe.nativeIssueDetail` |
| `lib/features/tts/widgets/tts_settings_section.dart` | trạng thái "Chưa khởi tạo được engine" nối chi tiết sau câu dịch qua kênh `Lỗi: {value0}` (**khóa đã có sẵn trong catalog 8 locale — không sinh khóa i18n mới**, không đụng file generated/ARB); nối suffix có 1 khoảng trắng |

- **Fallback không crash:** mọi đường vẫn đi try/catch cũ; probe chỉ đổi
  kiểu trả lời (bool giữ nguyên, thêm accessors) — không spawn, không nạp
  model khi thiếu thư viện (hợp đồng PSRC-187 giữ nguyên, test psrc187
  vẫn khớp: `contains('not bundled')`).
- **Thông báo phân biệt 4 lớp:** thiếu file / thiếu phụ thuộc / sai kiến
  trúc hiện qua câu `Lỗi: …` cạnh câu dịch; **lỗi khởi tạo** (nạp được
  thư viện nhưng `vieneu_tts_create` thất bại) đi vòng
  `classifyVieneuNativeLoadError` như cũ (model spec / sea_g2p / giọng /
  khác) — kiểm hồi quy trong test.

### 4.2 Test (`test/tts/vieneu_native_library_issue_test.dart`)

- 12 ca phân loại thuần: Windows 126 (file có/không), Windows 193, Linux
  `wrong ELF class`/`invalid ELF header`, `cannot open shared object file`,
  procedure-not-found, lỗi lạ → `loadFailed`.
- Câu chi tiết: 5 lớp ra 5 câu khác nhau, không cắt mất khi lỗi OS dài.
- Hồi quy PSRC-171: 4 lỗi nạp model vẫn phân loại đúng, không trùng câu.
- Hợp đồng code: core nối chi tiết vào lỗi worker + StateError; engine
  ghi `lastInitError`; settings dùng kênh `Lỗi:`; TtsService truyền detail.

### 4.3 CI Windows: verify beyond grep (`scripts/ci/verify_vieneu_windows_dlls.ps1`)

Giữ 3 kiểm cũ (tên file, export FFI, export C ABI sea-g2p), thêm:

1. **Kiến trúc:** `dumpbin /headers` — mọi DLL phải `x64` (sai ⇒ fail).
2. **Bảng import:** `dumpbin /dependents` — mỗi phụ thuộc phải nằm trong
   thư mục đóng gói, hoặc là DLL hệ thống Windows đã biết, hoặc là DLL
   VC++ Redist (báo `::notice` — máy đích phải cài VC++ Redist; đóng gói
   kèm = đổi cách link CRT, **ngoài phạm vi** thư này).
3. **Nạp thử thật:** `LoadLibraryExW(LOAD_WITH_ALTERED_SEARCH_PATH)` từng
   DLL — lỗi **126 ⇒ thiếu phụ thuộc · 193 ⇒ sai kiến trúc · 127 ⇒ thiếu
   export** — fail đúng lớp. Đây là "test loader" trên runner CI.

Chạy tại: `build_final_complete.yml` (Release), `vieneu-engine-windows.yml`,
`build_vieneu_windows.ps1` (đã có sẵn, không đổi workflow nào).

### 4.4 Audit release (`vieneu_desktop_release_audit.yml`)

- Thêm **đối chiếu SHA256** với `SHA256SUMS.txt` của release (đúng SHA khi
  có CI — nghiệm thu mục 2); không có file sums ⇒ notice, không fail.
- Đọc **byte header PE** từng DLL trong ZIP (MZ/PE + machine x64/x86/ARM64)
  — vẫn **không thực thi** archive (giữ nguyên nguyên tắc "do not execute").

## 5. Đối chiếu nghiệm thu

| Yêu cầu (thư) | Trạng thái | Bằng chứng |
|---|---|---|
| Phân biệt thiếu file / phụ thuộc / sai kiến trúc / lỗi khởi tạo | ✅ code + test | §4.1, §4.2 |
| Fallback không crash | ✅ (giữ nguyên try/catch; probe không đổi hành vi) | psrc187/psrc171/psrc249 giữ nguyên ký |
| Kiểm artifact đúng SHA khi có CI | ✅ audit workflow | §4.4 |
| Xác minh thư viện VÀ phụ thuộc đóng gói, không chỉ grep | ✅ imports + LoadLibrary trong verify | §4.3 |
| Không tải nhị phân nguồn không rõ / không đổi toolchain | ✅ | chỉ đọc byte, không tải DLL lạ, không đổi CRT link |
| Chưa có máy thật: báo rõ chưa kiểm chạy/nghe từng OS | ✅ | §1.4 |
| Điều phối THƯ-26, không sửa cùng phần | ✅ | §0 đối chiếu PR #377 |
| Linux: chỉ khảo sát, KHÔNG tự triển khai | ✅ | §3, §6 |
| Không sửa cổng/README/KANBAN | ✅ | `git diff --name-only` |

## 6. Còn mở — cần Owner / HUB quyết

1. **Owner xác nhận bản đang dùng** (xem §2): Windows 1.40.0-Beta / 1.39.0
   Beta / bản cũ hơn / Linux tar.gz? Cách lấy bằng chứng nhanh trên máy
   Owner:
   - Windows: chạy app → Cài đặt › VieNeu, chụp nguyên văn thông báo;
     mở thư mục cạnh `in4up.exe`, chụp danh sách file (có `vieneu_tts.dll`?);
     `powershell -c "(Get-Item .\in4up.exe).VersionInfo | fl *"` .
   - Linux: `ldd in4up | grep -i vieneu` + danh sách thư mục cài.
   - Nếu Windows có DLL mà app vẫn báo thiếu: chạy
     `dumpbin /dependents vieneu_tts.dll` (hoặc gửi 3 file DLL) để đối chiếu
     lớp lỗi 126 — máy đích có thể thiếu **VC++ Redistributable** (CI nay đã
     báo notice lớp này).
2. **Linux đóng gói engine (tính năng mới — CHƯA làm):** phương án:
   - **A (mặc định, hiện tại):** giữ "chưa hỗ trợ trên nền tảng này", dùng
     Piper/Edge — không rủi ro.
   - **B:** job `build-linux` dựng `libvieneu_tts.so` + 2 lib phụ (cùng
     CMake `android/vieneu` với target Linux), `patchelf`/`RPATH $ORIGIN`
     để `dlopen` cạnh exe, thêm bước verify tương ứng.
   - **C:** tách tarball "engine Linux" tải trong app (giống model GGUF).
   - HUB/Owner chọn rồi cấp thư riêng — đợt này không code.
3. **`build.yml` (legacy, tag `v*` + workflow_dispatch) vẫn publish ZIP
   Windows KHÔNG có engine** (không có bước build/verify VieNeu). 13 tag
   `v*` cũ đã qua thời VieNeu nên chưa thấy bản nào bị ảnh hưởng, nhưng
   `workflow_dispatch` vẫn có thể đẩy ZIP thiếu engine kèm `allowUpdates`.
   → HUB chốt: so parity (copy 3 bước từ `build_final_complete`) hay退役
   workflow này cho việc publish.
4. **1.40.1 → 1.40.7 không phát hành ZIP Windows** — nếu Owner đang ở bản
   Android-only thì "thiếu engine desktop" không thể xảy ra trên đó; cần
   HUB giải thích ngưng phát hành Windows (job fail hay cố ý?).

## 7. Phân biệt bằng chứng / suy luận

| Fact (có nguồn) | Suy luận (chưa chứng minh) |
|---|---|
| Asset list từng release (GitHub API) | Owner đang dùng bản nào |
| HUB: ZIP 1.40.0-Beta chứa 3 DLL (tên file trong archive) | DLL nạp được trên máy Owner |
| CI: Build Windows App success @1.39.0/1.40.0 (verify chạy trên runner) | máy Owner không thiếu VC++ redist |
| Code tag 1.39/1.40: không nguồn phát "chưa kèm engine (libvieneu_tts)" | Owner thấy câu nào thật sự (có thể paraphrase / bản cũ hơn) |
| Linux 1.40.2 không có tên thư viện VieNeu trong tar.gz | — (đúng thiết kế, §3) |
