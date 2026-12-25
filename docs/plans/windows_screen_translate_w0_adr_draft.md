# BẢN THẢO ADR — Dịch màn hình desktop (Windows + Linux): capture, OCR, toạ độ, overlay, đóng gói

- **Mã việc:** `XLAT-SCR-WIN-001` · giai đoạn **W0** · PLAN-037
- **Ngày:** 2026-12-10 · nhánh `arena/338cf06a-in4up`
- **Trạng thái:** 📝 **BẢN THẢO.** Owner đã chốt D-1…D-4 = mặc định
  (2026-12-10) và yêu cầu thêm **Linux**. Phần Windows: **chưa có dòng nào được
  đo trên máy Windows.** Phần Linux: OCR Tesseract **đã đo** trong sandbox (ảnh
  tổng hợp); capture/portal **chưa đo**. Bổ sung cho ADR-0011, không thay thế.
- **Thư cấp việc:** `docs/Bangiao/THU-9-XLAT-SCR-WIN-001-2026-12-10.md`
- **Bảng đo đi kèm:** `docs/plans/windows_screen_translate_w0_spike.md`

> **Vì sao file này nằm ở `docs/plans/` chứ chưa ở `docs/adr/`.** Hai lý do đo
> được: (1) `docs/adr/*` là file nam châm loại *chỉ thêm* — land rồi thì agent
> con không sửa được dòng cũ, mà bản thảo này **phải** sửa sau khi có số đo;
> (2) `tool/refresh_readme_stats.py` đếm file `docs/adr/[0-9]*.md` (đang 125)
> và so với README — thêm một ADR làm cổng `docs_stats_guard` đỏ, còn README
> thì agent con không được sửa. Khi owner chốt, **cổng** chép nội dung đã chốt
> thành `docs/adr/0101-…md` và cập nhật README trong cùng lần land.

## Cách đọc nhãn

- `[repo]` — đọc trực tiếp từ file trong repo tại `98d55dd`, kiểm lại được.
- `[chưa đo]` — theo tài liệu Microsoft **mà agent nhớ**. Sandbox không có
  Windows và chỉ ra mạng tới github/npm/pypi, nên agent **không tra lại được**
  tài liệu gốc. Coi là giả thuyết cho tới khi bảng spike có số.
- `[đã đo: sandbox]` — agent đo trong sandbox Linux (Debian 12, 2 vCPU Xeon
  2,6 GHz), tái lập được bằng `scripts/qa/screen_translate_tesseract_spike.py`.
  Ảnh thử là ảnh **tổng hợp** — xem giới hạn ở bảng đo.
- `[đã đo: máy thật …]` — chưa có dòng nào. Chỉ người chạy trên máy thật được ghi.

## Bối cảnh

- Thẻ "Dịch màn hình" trên Windows hiện báo "Chỉ Android":
  `ScreenTranslateChannel.platformSupported` là `!kIsWeb && Platform.isAndroid`
  (`lib/features/screen_translate/screen_translate_channel.dart:36`) `[repo]`.
- Runner đã khai `PerMonitorV2` (`windows/runner/runner.exe.manifest:5`) `[repo]`.
- `windows/` chưa có dòng code nào cho `screentranslate`; runner chưa đăng ký
  `MethodChannel` nào trong `windows/runner/*.cpp` `[repo]`.
- Lane Android gửi **pixel** lên Dart, Dart chạy ML Kit rồi dịch
  (`screen_translate_controller.dart`, khoá `pixels`, `rowStride`) `[repo]`.
  ML Kit không chạy trên desktop.
- CI build Windows (`build.yml`, `build_final_complete.yml`) chỉ chạy khi đẩy
  tag hoặc bấm tay; cả thư mục workflow là file nam châm `[repo]`.

## Quyết định đề xuất

### Q1 — Backend capture: `Windows.Graphics.Capture`, một frame cho một lần bấm

1. Lấy item bằng `IGraphicsCaptureItemInterop::CreateForMonitor(HMONITOR)`
   `[chưa đo]` — cần Windows 10 1903 (build 18362) `[chưa đo]`.
2. `Direct3D11CaptureFramePool::CreateFreeThreaded` (BGRA8, 1 buffer) →
   `CreateCaptureSession` → `StartCapture` → nhận **một** frame → chép sang bộ
   nhớ CPU → đóng session, pool, item **ngay** `[chưa đo]`. Không giữ session
   sống giữa hai lần bấm ⇒ không thể thành vòng lặp chụp.
3. Quá 2 giây chưa có frame ⇒ lỗi `captureTimeout`.
4. `IsCursorCaptureEnabled = false` nếu thuộc tính có mặt (Windows 10 2004+)
   `[chưa đo]` để con trỏ không bị OCR.
5. **Giữ viền vàng của hệ thống** (không xin `Borderless`): đó là dấu hiệu
   riêng tư do Windows vẽ, và session chỉ sống dưới một giây `[chưa đo:` viền có
   lọt vào frame không, có nháy khó chịu không — mục S2-3 của bảng spike`]`.

**Vì sao không dùng `GraphicsCapturePicker` cho luồng A** (kế hoạch mục 2 ghi
"picker hệ thống"; mục 6 đã tự cảnh báo đừng giả định picker): item do picker
trả về **không cho biết** nó là `HMONITOR` nào hay toạ độ ở đâu `[chưa đo]`, mà
overlay phải đặt đúng lên màn hình đó. Picker còn cho chọn *cửa sổ*, khi đó
không có cách hợp lệ để biết cửa sổ nằm ở đâu. Đề xuất thay bằng bộ chọn màn
hình **trong app** (danh sách màn hình + nút "nhận diện" hiện số lên từng màn
hình); cú bấm chọn màn hình chính là hành động khởi tạo của người dùng. Máy một
màn hình thì nút "Dịch toàn màn hình" là hành động đó. → **Owner chốt ở D-1.**

### Q1b — Luật fallback: không có fallback âm thầm

`GraphicsCaptureSession::IsSupported()` sai, build < 18362, hoặc
`CreateForMonitor` lỗi ⇒ `capabilities.captureSupported = false` kèm mã lý do;
thẻ hiện thông báo capability. **Không** `BitBlt`, **không** `PrintWindow`,
**không** Desktop Duplication. Frame toàn đen ⇒ báo `blankFrame` ("nội dung
được bảo vệ hoặc không chụp được"), không thử cách khác.

### Q2 — Backend OCR: `Windows.Media.Ocr` sau một seam; Tesseract để ngỏ

| | `Windows.Media.Ocr` | Tesseract đóng gói |
|---|---|---|
| Offline | có `[chưa đo]` | có |
| Dung lượng thêm | 0 MB (có sẵn trong Windows) | dữ liệu `eng` 4,11 MB + `vie` 0,53 MB; `libtesseract` 5,73 MB + `libleptonica` 3,18 MB (bản Linux) `[đã đo: sandbox]`; bản DLL Windows **chưa đo** |
| Giấy phép | thành phần hệ điều hành | Apache-2.0 (`LICENSE` của `tessdata_fast` @ `8741641`) `[đã đo: sandbox]` |
| Bounding box | theo **từ**; dòng không có box ⇒ hợp các từ `[chưa đo]` | theo từ/dòng |
| Ngôn ngữ | theo gói OCR **đã cài trên máy** | theo file `traineddata` đóng kèm |
| Tiếng Việt có dấu | **agent tin là KHÔNG có trong danh sách** `[chưa đo]` — đây là câu hỏi số 1 của spike | model `vie`: CER 0–6,1 % trên câu tiếng Việt 12–28 px; model `eng` trên cùng câu: 22–28 % (mất dấu) `[đã đo: sandbox]` |
| Pāḷi Roman (ā ī ū ṅ ñ ṭ ḍ ṇ ḷ ṃ) | không có bộ nhận dạng riêng `[chưa đo]` | **mất dấu với mọi model**: CER 13,6–15,6 %; `script/Latin` (89 MB) còn 7,8–8,4 % `[đã đo: sandbox]` |
| Đụng CI/đóng gói | không | phải sửa workflow build (file nam châm) + kiểm DLL trong artifact |

**Đề xuất:** bản đầu dùng `Windows.Media.Ocr`, chạy ở **native**, sau một seam
trả *khối chữ* (kế hoạch gọi là `OcrBlocksRecognizer`). Controller đã có sẵn
seam `ScreenOcrRunner` (`screen_translate_controller.dart:53`) `[repo]`, nhưng
seam đó nhận **pixel**; Windows cần seam ở bậc sau — nhận khối đã OCR.
Ngôn ngữ nguồn không có bộ nhận dạng ⇒ lỗi
`ocrLanguageMissing` + chỉ dẫn cài (Settings → Time & language → Language →
thêm ngôn ngữ → tính năng nhận dạng ký tự quang học `[chưa đo:` đường dẫn đúng
trên Windows 10 và 11`]`). **Không tự tải.** Tesseract chỉ thêm (cùng seam) nếu
spike xác nhận thiếu tiếng Việt **và** owner cần tiếng Việt làm ngôn ngữ nguồn
ngay bản đầu → **D-2**.

Lưu ý phạm vi: ca dùng chính là *chữ nước ngoài trên màn hình → tiếng Việt*,
cần bộ nhận dạng của **ngôn ngữ nguồn** (ví dụ tiếng Anh), không cần bộ tiếng
Việt. Thiếu tiếng Việt chỉ chặn chiều *chữ Việt trên màn hình → ngôn ngữ khác*.

`OcrEngine.MaxImageDimension` giới hạn cạnh ảnh `[chưa đo:` giá trị`]`. Frame
vượt giới hạn ⇒ native thu nhỏ đúng một lần và báo `ocrScale`; Dart nhân lại
(xem Q4). Native không tự nhân.

### Q3 — Windows tối thiểu

- **Tính năng:** Windows 10 1903, build 18362 `[chưa đo]`. Thấp hơn: app vẫn
  chạy, thẻ báo "bản Windows này chưa hỗ trợ dịch màn hình".
- **Đủ bộ** (loại overlay khỏi capture bằng affinity, tắt con trỏ): Windows 10
  2004, build 19041 `[chưa đo]`.
- Nghiệm thu trên **cả** Windows 10 và Windows 11 như kế hoạch mục 5.

### Q4 — DPI, virtual desktop và MỘT nơi đổi toạ độ

Luật đề xuất, hai vế:

> **Native không bao giờ nhân/chia/cộng toạ độ của khối chữ. Dart không bao giờ
> thấy toạ độ virtual desktop.**

- Mọi số native gửi lên là **pixel vật lý, gốc tại góc trên-trái của màn hình
  được chụp** (monitor-local). Frame của màn hình M có kích thước đúng bằng
  `rcMonitor` của M `[chưa đo]`.
- Cửa sổ overlay phủ **đúng** `rcMonitor` của M bằng `SetWindowPos` theo pixel
  vật lý ⇒ toạ độ trong cửa sổ = toạ độ trong frame. Gốc âm của virtual desktop
  chỉ xuất hiện ở **một** lời gọi đặt cửa sổ, không đi vào phép tính nào.
- Nơi đổi toạ độ duy nhất: hàm Dart đang có `mapCaptureRectToOverlay`
  (`screen_translate_geometry.dart`) `[repo]`, với `ScreenCaptureGeometry` mà
  `screen = rcMonitor`, `capture = rcMonitor × ocrScale`,
  `devicePixelRatio = dpi / 96`, `fontScale = TextScaleFactor / 100`.
- Vùng kéo chọn: lớp chọn báo hình chữ nhật monitor-local qua các khoá đang có
  `regionLeft/Top/Right/Bottom` `[repo]`. Native cắt đúng hình đó (cắt là chép
  vùng con, không phải đổi hệ toạ độ) và trả box theo gốc vùng cắt; Dart cộng
  lại gốc vùng — đúng như lane Android đang làm.
- Scaling 100/125/150/200% chỉ ảnh hưởng **cỡ chữ** (`dpi / 96`), không ảnh
  hưởng vị trí, vì runner đã `PerMonitorV2` `[repo]`.
- Màn hình bị đổi (`WM_DISPLAYCHANGE`) giữa lúc chụp và lúc vẽ ⇒ huỷ kết quả
  với `displayChanged`; không vẽ lên hình học cũ.

### Q5 — Overlay của app không được lọt vào ảnh chụp

1. **Bảo đảm chính:** huỷ/ẩn overlay kết quả, lớp chọn vùng và (nếu đang nằm
   trên màn hình đích) cửa sổ chính của In4Up **trước** khi chụp; chờ DWM dựng
   xong một khung (`DwmFlush`) và chỉ nhận frame có mốc thời gian sau lúc ẩn
   `[chưa đo:` cần một hay hai nhịp`]`.
2. **Lớp phụ:** `SetWindowDisplayAffinity(WDA_EXCLUDEFROMCAPTURE)` cho overlay
   và lớp chọn khi build ≥ 19041 `[chưa đo]`; lời gọi lỗi thì bỏ qua, vì bước 1
   mới là bảo đảm.
3. Overlay kết quả gồm **hai** cửa sổ: lớp bong bóng xuyên chuột hoàn toàn
   (`WS_EX_LAYERED | WS_EX_TRANSPARENT | WS_EX_TOPMOST | WS_EX_NOACTIVATE`) và
   một dải điều khiển nhỏ nhận chuột (Đóng / Chụp lại) `[chưa đo]`. Lý do:
   `HTTRANSPARENT` không chuyển chuột sang cửa sổ của tiến trình khác
   `[chưa đo]`, nên một cửa sổ duy nhất sẽ hoặc chặn hết chuột hoặc không bấm
   được nút.
4. Đóng bằng `Esc`: đăng ký hotkey `Esc` **chỉ trong lúc overlay đang hiện**,
   gỡ ngay khi đóng `[chưa đo]`.

### Q6 — Đóng gói

- Viết bằng C++/WinRT trong runner (`windows/runner/screen_translate/`), header
  có sẵn trong Windows SDK `[chưa đo:` trên runner `windows-latest``]`. **Không
  thêm gói pub ⇒ không đụng `pubspec.yaml`. Không thêm DLL. Không kèm dữ liệu
  OCR.**
- Capture + OCR chạy trên luồng nền (apartment đa luồng); kết quả về luồng
  platform bằng `PostMessage` tới cửa sổ runner rồi mới gọi `MethodChannel`
  `[chưa đo]`. Không gọi `.get()` trên luồng giao diện.
- Vẽ overlay bằng Direct2D/DirectWrite + `UpdateLayeredWindow` `[chưa đo]`.
- Oracle biên dịch: hiện chỉ có `build.yml` bấm tay với `build_windows`. Một
  job biên dịch nhẹ riêng (kiểu `cabin-windows-native.yml`) cần sửa workflow ⇒
  cần nhãn `nam-cham:owner-duyet` → **D-4**.

### Hợp đồng kênh `in4up/screentranslate` trên Windows

Giữ tên kênh và mọi khoá Android đang có `[repo]`. Windows chỉ có **một** engine
Flutter nên không dùng kênh `…/worker`. Khác biệt cốt lõi so với Android:
**pixel không rời native** — native trả khối chữ đã OCR, không trả ảnh.

| Hướng | Method | Tham số → kết quả |
|---|---|---|
| Dart → native | `isSupported` | → `bool` (đang có) |
| Dart → native | `capabilities` *(mới)* | → `captureSupported`, `captureReason`, `osBuild`, `excludeFromCapture`, `ocrLanguages[]`, `displays[]` |
| Dart → native | `listDisplays` *(mới)* | → `[{displayId, primary, width, height, dpi}]` — **không** có toạ độ virtual desktop |
| Dart → native | `identifyDisplays` *(mới)* | hiện số lên từng màn hình ~1,5 giây |
| Dart → native | `captureDisplay` *(mới)* | `displayId`, `sourceLanguage`, tuỳ chọn `regionLeft/Top/Right/Bottom` → kết quả frame (dưới) |
| Dart → native | `selectRegion` *(mới)* | `displayId` → `{status: ok/cancelled, displayId, region…}` |
| Dart → native | `showOverlay` *(mới)* | `displayId`, `blocks[]` = `ScreenBlock.toMap()` đang có |
| Dart → native | `hideOverlay` *(mới)* | → `bool` |
| native → Dart | `onOverlayClosed`, `onRecaptureRequested` *(mới)* | `displayId` |

Kết quả frame của `captureDisplay`: `displayId`, `captureWidth`,
`captureHeight`, `screenWidth`, `screenHeight`, `devicePixelRatio`, `fontScale`
(sáu khoá của `ScreenCaptureGeometry` đang có `[repo]`), `ocrScale`,
`ocrLanguage`, `pixelFormat: "bgra8888"` (chỉ để chẩn đoán), `blankFrame`,
`blocks[] = {text, left, top, right, bottom}` theo pixel của ảnh đã OCR.

Mã lỗi (`PlatformException.code`): `unsupportedOs`, `captureUnavailable`,
`captureTimeout`, `blankFrame`, `ocrLanguageMissing`, `regionTooSmall`
(< 16×16 px), `displayChanged`, `cancelled`.

Hệ quả phía Dart (việc của W1/W3, **không** làm trong W0):
`ScreenTranslateController` hiện bắt buộc có `pixels`; phải tách phần "khối chữ
đã OCR → dịch → bố cục" để Windows đi thẳng vào đó. `platformSupported` đổi
thành capability theo nền tảng.

## Phương án đã cân nhắc và loại

| Phương án | Vì sao loại |
|---|---|
| Desktop Duplication (DXGI) | chụp được mà không có dấu hiệu nào cho người dùng ⇒ trái nguyên tắc riêng tư; kế hoạch cấm fallback âm thầm |
| `BitBlt` / `PrintWindow` | kế hoạch cấm đích danh; sai với cửa sổ dựng bằng GPU |
| Gửi pixel lên Dart như Android | 4K BGRA ≈ 33 MB qua kênh mỗi lần; ảnh rời native là rủi ro riêng tư không cần có; Dart cũng không có OCR desktop |
| Overlay bằng cửa sổ Flutter thứ hai | Flutter 3.44.1 (bản CI đang ghim `[repo]`) — hỗ trợ đa cửa sổ desktop `[chưa đo]`; cửa sổ Win32 thuần nhẹ và kiểm soát được kiểu cửa sổ |
| Plugin pub có sẵn cho capture/OCR | thêm phụ thuộc ⇒ sửa `pubspec.yaml` (file nam châm), và chưa plugin nào được kiểm theo luật riêng tư của kế hoạch |

## Quyết định owner — ✅ ĐÃ CHỐT 2026-12-10

Owner trả lời qua chat: *"d1 tới d4 đều theo mặc định"*. Cột phải là phương án
đã chốt.

| # | Câu hỏi | **Đã chốt** |
|---|---|---|
| D-1 | Luồng A dùng **picker hệ thống** (đúng chữ kế hoạch, nhưng không biết màn hình nào được chọn ⇒ không đặt overlay chính xác được) hay **bộ chọn trong app** + `CreateForMonitor`? | bộ chọn trong app |
| D-2 | Bản đầu có bắt buộc OCR **chữ Việt có dấu trên màn hình** (chiều Việt → khác) không? Nếu có và spike xác nhận Windows OCR thiếu tiếng Việt ⇒ phải đóng gói Tesseract. | không bắt buộc; chiều nước ngoài → Việt trước |
| D-3 | Khi bấm dịch từ trong app, cửa sổ In4Up **tự thu nhỏ** trước khi chụp (như Snipping Tool)? Và có hotkey toàn cục không, tổ hợp nào? | tự thu nhỏ; hotkey để sau W3 |
| D-4 | Spike phần S2 (chụp thật, viền, affinity, nội dung bảo vệ) cần code native chạy được. Cho phép **(a)** một workflow spike riêng (cần nhãn `nam-cham:owner-duyet`), hay **(b)** coi code capture của W1 là phương tiện spike, build bằng `build.yml` bấm tay rồi owner chạy `.exe`? | (b) |

## Lane Linux (owner thêm 2026-12-10)

Owner: *"nếu bạn làm được thì hãy làm cho linux luôn thay vì chỉ win"*.

Bối cảnh `[repo]`: runner Linux là GTK3 (`linux/CMakeLists.txt:57`); bản phát
hành là gói `tar.gz` (job `build-linux` trong `build_final_complete.yml`); gói
`dbus` chỉ có mặt gián tiếp trong `pubspec.lock`; KANBAN **chưa có thẻ** dịch
màn hình cho Linux (chỉ có `XLAT-SCR-001…006` và `XLAT-SCR-WIN-001`).

### L1 — Capture: chỉ qua `xdg-desktop-portal`

Không có portal ⇒ lỗi capability. **Không** `XGetImage`/`XShm` — đó là bản Linux
của `BitBlt`: chụp được mà người dùng không hề biết.

| | Portal `Screenshot` (interactive) | Portal `ScreenCast` + PipeWire |
|---|---|---|
| Hành động của người dùng | giao diện chụp của hệ thống, mỗi lần; người dùng tự chọn màn hình / cửa sổ / vùng | hộp thoại hệ thống chọn màn hình |
| Frame | **portal ghi file PNG**, app đọc xong phải xoá | trong bộ nhớ |
| Biết vị trí trên màn hình | **không** — ảnh đã cắt, không kèm toạ độ | có (`position`, `size` của stream) |
| Code native | một lời gọi D-Bus + chờ tín hiệu `Response` | client PipeWire/GStreamer, thêm phụ thuộc build |
| Vẽ đè đúng chỗ lên app khác | không làm được | làm được **nếu** cửa sổ trong suốt toàn màn hình chạy được |

Cả bảng `[chưa đo]`.

**Đề xuất bản đầu:** portal `Screenshot` ở chế độ interactive, và hiện kết quả
trong **một khung bên trong In4Up** (ảnh vừa chụp + khối dịch vẽ đè lên ảnh),
**không** vẽ đè lên ứng dụng khác. Lý do: Wayland không cho ứng dụng tự đặt vị
trí cửa sổ hay giữ cửa sổ luôn nổi `[chưa đo]`, nên overlay đúng chỗ là phần
rủi ro nhất của lane Linux; còn giao diện chụp của hệ thống đã lo cả "chọn màn
hình" lẫn "kéo chọn vùng". `ScreenCast` + overlay đúng chỗ để giai đoạn 2.

Điểm lệch so với kế hoạch Windows mục 3.1 ("tránh tạo ảnh tạm ra đĩa"): portal
**tự ghi** PNG ra đĩa, vị trí do môi trường desktop quyết định `[chưa đo]`. App
xoá file ngay sau khi giải mã; xoá hỏng thì báo người dùng. → **DL-1**.

### L2 — OCR: Tesseract `[đã đo: sandbox]`

Đo bằng `scripts/qa/screen_translate_tesseract_spike.py`, Tesseract 5.5.4,
`tessdata_fast` @ `8741641`, ảnh tổng hợp 1920×1080, chữ 12–28 px, nền sáng và
tối. Bảng đầy đủ ở `windows_screen_translate_w0_spike.md`. Tóm tắt:

| Model | Dữ liệu | CER câu Anh | CER câu Việt | CER Pāḷi | Thời gian cả ảnh |
|---|---|---|---|---|---|
| `eng` | 4,11 MB | 0 % | 22–28 % | 14–16 % | 1,0–1,5 s |
| `vie` | 0,53 MB | 0–1,7 % | 0–6,1 % | 14–15 % | 0,9–1,6 s |
| `eng+vie` | 4,64 MB | 0 % | 0,7–6,8 % | 14 % | 1,4–2,4 s |
| `script/Latin` | 89,38 MB | 0 % | 11–16 % | 8 % | 1,5–2,6 s |

Rút ra:
- Tiếng Việt **cần** model `vie`; `eng` làm mất dấu. `eng+vie` đọc được cả hai
  ⇒ dùng cho chế độ nguồn `AUTO`.
- Hộp dòng khớp hộp mực thật: IoU ≥ 0,95 trên câu.
- Chế độ phân trang: `--psm 11` hoặc `3`. `--psm 6` **hỏng** trên bố cục hai
  cột (CER 44–100 %).
- **Pāḷi Roman không dùng được** với model có sẵn: `ā ṃ ṅ ṇ ṭ ḍ ḷ` bị đọc thành
  `ä m n t d l`. Bản đầu trên Linux: Anh + Việt, không Pāḷi.
- Chữ cái có dấu đứng rời (không có ngữ cảnh từ) sai 60–100 % — ca khó có chủ
  đích, ghi lại để không ai kỳ vọng nhầm.

**Giới hạn của phép đo:** ảnh do Pillow vẽ, một phông (DejaVu Sans), nền phẳng.
Màn hình thật có ClearType, phông khác, chữ trên nền ảnh ⇒ con số trên là cận
trên dễ chịu. Chưa đo ảnh chụp thật.

**Đề xuất:** gọi chương trình `tesseract` của hệ thống qua stdin/stdout, đầu ra
TSV `[chưa đo:` đường stdin với CLI thật`]` — không ghi file tạm, không thêm phụ
thuộc build. Thiếu chương trình hoặc thiếu ngôn ngữ ⇒ `ocrLanguageMissing` kèm
chỉ dẫn (`sudo apt install tesseract-ocr tesseract-ocr-vie`); **không tự tải**.
Đóng gói Tesseract vào `tar.gz` là phương án 2 → **DL-2**.

### L3 — Toạ độ

Kết quả hiện trong khung của app nên chỉ có **một** hệ toạ độ: pixel của ảnh.
Vẫn dùng `mapCaptureRectToOverlay` với `screen` = kích thước ảnh trong khung.
Không có virtual desktop, không có DPI theo màn hình.

### L4 — Đóng gói

- Lời gọi portal: viết bằng GIO trong `linux/runner/` — runner đã dùng
  `GApplication` của GIO (`my_application.cc:23`) `[repo]`, còn `GDBus` có dùng
  được mà không thêm dòng CMake nào hay không thì `[chưa đo]` ⇒ không đụng
  `pubspec.yaml`. Dùng gói Dart `dbus` thì phải khai
  trong `pubspec.yaml` — file nam châm.
- Gọi Tesseract: thuần Dart (`Process`), không cần code native.

### Quyết định cho Linux — chờ owner

| # | Câu hỏi | Mặc định nếu không trả lời |
|---|---|---|
| DL-1 | Bản đầu Linux hiện kết quả trong **khung của In4Up** (không vẽ đè lên app khác), và chấp nhận portal ghi PNG tạm rồi app xoá ngay? | có |
| DL-2 | Tesseract: người dùng **tự cài gói hệ thống**, hay In4Up **đóng kèm** (thêm ít nhất 13,6 MB: `libtesseract` 5,73 + `libleptonica` 3,18 + `eng` 4,11 + `vie` 0,53 `[đã đo: sandbox]`; chưa tính thư viện ảnh mà leptonica cần; phải sửa workflow build)? | tự cài gói hệ thống |
| DL-3 | Linux cần **thẻ KANBAN riêng** (gợi ý `XLAT-SCR-LNX-001`). Agent con không được sửa KANBAN ⇒ cổng tạo khi land. Trước lúc đó phần Linux đi nhờ thư 9. | cổng tạo thẻ khi land |

## Điều kiện để bắt đầu W1 (cả hai lane)

D-4 đã chốt phương án (b), nhưng ba điều sau phải có trước, nếu không code viết
ra **không được máy nào kiểm**:

1. **Oracle Dart cho `test/screen_translate/` đang chết trên nhánh con.** Job
   `analyze-and-locale-test` đỏ ở bước `Tự kiểm hộp thư đa agent`: clone depth-1
   của CI không có ref `origin/arena/01a0251e-in4up` ⇒ `hop_thu.py --xem` thoát
   mã 2 ⇒ `test_hop_thu.py` hỏng 2/24 ca. Hệ quả: bước cài Flutter bị bỏ qua;
   trong 109 bước có 45 bị bỏ qua và 15 bước `if: always()` chết vì
   `flutter: command not found` (mã 127) — tức `flutter analyze` và
   `flutter test test/screen_translate/` (`app_analyze.yml:1298`, nơi duy nhất
   chạy thư mục test này) **chưa hề thực thi**. Thấy ở run 48600494342 và run PR
   48610256401 của nhánh này, và ở nhánh `arena/65d5126b-in4up`; tái hiện bằng
   `git clone --depth 1 --branch <nhánh con>`. Sửa nằm ở workflow hoặc `tool/`
   — việc của cổng. Các job khác của workflow (ví dụ `web-build-validation`)
   vẫn xanh, nhưng không job nào chạy `test/screen_translate/` `[repo]`.
2. **Oracle native phải do owner bấm.** `build.yml` và
   `build_final_complete.yml` khi bấm tay sẽ **đẩy sản phẩm lên GitHub Release**
   mang nhãn `version_name` (`build.yml:140`, `:301`) `[repo]`. Agent không tự
   bấm một việc tạo bản phát hành công khai.
   Lối ra có tiền lệ trong repo: `cabin-windows-native.yml` biên dịch riêng
   thư mục `windows/cabin_audio/` bằng CMake trên `windows-latest` mỗi lần đẩy
   nhánh `arena/**`, không cần Flutter, không tạo Release `[repo]`. Nếu cổng
   thêm một workflow cùng kiểu cho code capture/OCR thì W1 có oracle tự động —
   khi đó Q6 nên đổi thành thư viện CMake đứng riêng thay vì nằm trong runner.
3. **Code native chưa biên dịch không được land vào hub.** Runner Windows và
   Linux chỉ được biên dịch khi đẩy tag hoặc bấm tay hai workflow trên `[repo]`
   ⇒ một lỗi biên dịch trong runner sẽ nằm im cho tới đúng lúc phát hành.

## Điều bản thảo này KHÔNG khẳng định

- Không khẳng định bất kỳ API nào ở trên chạy đúng như mô tả trên máy thật.
- Không khẳng định Windows OCR thiếu tiếng Việt — đó là điều agent *tin*, và là
  phép đo đầu tiên của script spike.
- Không đưa con số nào cho **Windows OCR**: chưa đo. Con số Tesseract là đo
  trên ảnh tổng hợp trong sandbox, không phải trên màn hình thật.
- Không khẳng định portal Linux hành xử như bảng L1 trên bất kỳ desktop nào.
- Không thay ADR-0011 và không đổi gì ở lane Android.
