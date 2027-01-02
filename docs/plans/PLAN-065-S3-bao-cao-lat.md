# PLAN-065 Phase 4 — báo cáo lát S3 (Quick Preview: thẻ kính nổi trên app khác)

> Branch: `arena/112e14d0-in4up` (base `8b78418`). Ngày: 2027-01-02.
> Path lát theo prompt: `phase4/s3-quick-preview` — **không dùng**: Arena
> fix branch của session này (`arena/112e14d0-in4up`, status `active`),
> integrator merge từ branch đó.
>
> **Trạng thái lát: code + test đã thi công, CI xanh ở HEAD code cuối
> (`73da36a`, run-id mục 4); cổng thật (overlay trên app khác) là NỢ QA
> MÁY THẬT — chưa tuyên bố đạt.**

## 0. Tóm tắt một đoạn

Bước 0 (khảo sát + spike quyền) kết luận **GO có thu hẹp phạm vi**: khuôn
bong bóng dịch màn hình cho phép giơ thẻ từ intent file, nhưng chỉ ở đường
**warm** (app đang chạy nền, intent tới qua `onNewIntent`) — intent lạnh
giữ nguyên đường mở thẳng hiện nay. Thi công: service thẻ
`QuickPreviewOverlayService` mới trong cùng thư mục `screentranslate`
(cùng khuôn FGS `specialUse` + `TYPE_APPLICATION_OVERLAY` + detach-listener
tự gỡ khi thu hồi quyền), điểm chặn một chỗ trong `MainActivity` trước khi
giao PSRC-222 router, mở reader qua đúng router cũ bằng `ACTION_OPEN`.
Thiếu quyền overlay / không phải PDF-Office / cold start ⇒ mở thẳng như
hiện nay (INV 2). Không sửa logic dịch màn hình, không tự xin quyền, không
thêm quyền Android mới.

## 1. BƯỚC 0 — Khảo sát + spike quyền SYSTEM_ALERT_WINDOW

### 1.1 Cách app hiện tại xin/trình bày quyền overlay

| Khía cạnh | Hiện trạng (file) |
|---|---|
| Khai quyền | `SYSTEM_ALERT_WINDOW` + `FOREGROUND_SERVICE_SPECIAL_USE` đã khai từ lane bong bóng (`AndroidManifest.xml:28,31`) — lát này **không thêm quyền nào** |
| Xin quyền | Chỉ từ thao tác user có giải thích trước: thẻ Cài đặt bong bóng gọi `requestOverlayPermission` → `Settings.ACTION_MANAGE_OVERLAY_PERMISSION` (`ScreenTranslatePlugin.openOverlaySettings`). Không nơi nào tự xin lúc mở app |
| Kiểm tra quyền | `Settings.canDrawOverlays` gói trong `ScreenTranslateService.hasOverlayPermission` (API < 23 coi như có); Dart đọc qua `status`/`hasOverlayPermission` và máy trạng thái `ScreenTranslatePermissionResolver` |
| Vẽ overlay | `TYPE_APPLICATION_OVERLAY` (API 26+) trong foreground service `specialUse` (API 34+ bắt buộc type tường minh; target 35) |
| Bị từ chối | `startBubbleSession` thấy thiếu quyền ⇒ đặt blockReason `overlay`, báo bằng toast/rung/thông báo rồi `stopSelf` — không giả vờ sống |
| Bị thu hồi giữa chừng | `overlayDetachListener` của bong bóng: view bị hệ thống gỡ khỏi cửa sổ; chỉ kết luận thu hồi khi `canDrawOverlays` đã `false` thật (phân biệt với tự gỡ để gắn lại — IN4-17) ⇒ `onOverlayRevoked()` → dừng phiên, gỡ overlay, báo hướng dẫn bật lại |

### 1.2 Điểm mở reader từ intent file (PSRC-222)

`MainActivity.captureIncomingFileIntent` chép URI ngoài vào
`in4up_incoming` ngay ở native (`IncomingFileResolver`), rồi giao payload
cho Dart qua kênh `in4up/files` (`onIncomingFile` khi warm,
`getInitialIncomingFile` khi lạnh). Dart `IncomingFileRouter` bền hoá lần
hai vào thư mục theo loại rồi mới gọi host mở reader. Hai đặc tính quyết
định thiết kế S3:

1. **Warm hay lạnh phân biệt được sạch ở native** (`isInitialLaunch`) nhưng
   không có trong payload Dart — nên điểm chặn "chỉ warm mới giơ thẻ" phải
   nằm ở `MainActivity`, không nằm ở router.
2. Payload native đã là **đường dẫn tệp nội bộ bền hoá**, nên thẻ có thể giữ
   đường dẫn này và lúc vuốt lên giao lại cho đúng router cũ mà không cần
   quyền `content://` (đã hết hạn) cũng không cần `in4up://open` (deep link
   đó từ chối `.docx`/`.pptx` — `DictDeepLink.allowedFileExtensions` chỉ có
   pdf/txt/md/epub/mdx/mdd).

### 1.3 Kết luận spike và các phương án đã cân nhắc

**GO, thu hẹp còn warm-intent.** Lý do từng phương án:

- **(A) Chặn ở MainActivity khi warm** (đã chọn): activity đang foreground
  tại lúc nhận intent ⇒ `startForegroundService` hợp lệ mọi API; giơ thẻ
  xong `moveTaskToBack(true)` trả người dùng về app nguồn với thẻ nổi ở
  đáy. Cold start giữ nguyên: engine chưa dựng xong, chưa có "app nguồn"
  chắc chắn, và mọi lỗi cold đều là lỗi mở file khó chịu hơn lợi ích UX.
- **(B) Chặn ở Dart router (sau bền hoá)**: bị loại vì (i) router không biết
  warm/lạnh, (ii) Dart phải gọi ngược native để `moveTaskToBack` — thêm
  mặt channel chỉ để mô phỏng thứ native đã biết sẵn, (iii) màn hình
  In4Up đã lên foreground lâu hơn.
- **(C) Mở rộng `ScreenTranslateService` sẵn có thay vì service mới**: bị
  loại. Service đó là một phiên sống dài gắn MediaProjection + engine nền +
  bong bóng; thẻ Quick Preview là một phiên ngắn không liên quan. Nhét
  action thẻ vào `onStartCommand` của nó nghĩa là một `startForegroundService`
  tới "phiên dịch" cho một việc không có gì chung, và `onOverlayRevoked`
  của nó sẽ teardown cả bản dịch đang sống vì một thẻ file. Thay vào đó:
  **file service mới ngay trong thư mục `screentranslate`**, dùng lại khuôn
  (FGS `specialUse`, overlay type, detach-listener, PendingIntent BAL +
  `FLAG_MUTABLE`, thông báo foreground) và được lane biên dịch Kotlin hiện
  có biên dịch cùng đợt. Đây là "mở rộng tối thiểu" theo đúng nghĩa prompt:
  một service mới trong lane overlay sẵn có, không fork hệ thứ hai.
- **(D) Thẻ là widget Flutter trong background engine**: bị loại. Cửa sổ
  overlay từ service không chứa được widget của engine UI đang nền; dựng
  FlutterView riêng trong service là bề mặt rủi ro lớn (vòng đời engine,
  attach cửa sổ) không kiểm chứng được từ sandbox — trong khi tiền lệ
  bong bóng/text-view native của chính repo đã được chấp nhận. Hệ quả:
  màu thẻ khai tại chỗ bằng `Color.argb` phía Kotlin (bên ngoài design_lint
  Dart); Dart không có widget thẻ nên nghiệm thu "widget test" được thay
  bằng gate thuần + channel test (ghi rõ ở mục 3).

**Rủi ro còn lại đã biết trước khi code** (đều là nợ QA, mục 5):
BAL khi mở activity từ thẻ (đã dùng PendingIntent + opt-in API 34+ như
bong bóng), ROM chặn `TYPE_APPLICATION_OVERLAY`/FGS `specialUse`, và
`PdfRenderer` với PDF mã hoá/hỏng.

## 2. Đã làm gì

| File | Nội dung |
|---|---|
| `android/.../screentranslate/QuickPreviewOverlayService.kt` (mới) | FGS `specialUse` ephemeral. `startFromActivity` kiểm: payload rỗng / ngoài PDF-Office / thiếu quyền ⇒ `false` (nơi gọi mở thẳng). Thẻ kính đáy màn hình: thumbnail trang đầu bằng `PdfRenderer` trên luồng nền (lỗi ⇒ nhãn đuôi tệp), tên file, hint vuốt lên, nút đóng 48dp. Vuốt lên/chạm ⇒ `ACTION_OPEN` qua PendingIntent BAL; vuốt xuống/đóng ⇒ tắt. Detach-listener tự gỡ + `stopSelf` khi quyền bị thu hồi giữa phiên. Kiểm quyền hai lần (cổng vào + trước `addView`) |
| `android/.../MainActivity.kt` | Trong `captureIncomingFileIntent` (đường warm): đủ điều kiện ⇒ giơ thẻ + `moveTaskToBack(true)` + chưa giao Dart. Nhánh `ACTION_OPEN` ở `onNewIntent`/`onCreate`: dựng payload PSRC-222 từ extra đã bền hoá, giao qua `in4up/files` (hoặc giữ `pendingIncomingFile` khi listener chưa sẵn) |
| `android/.../ScreenTranslatePlugin.kt` | Thêm `showQuickPreview`/`dismissQuickPreview` vào control channel `in4up/screentranslate` dùng chung — mặt điều khiển từ Dart, cùng hợp đồng khoá payload |
| `android/app/src/main/AndroidManifest.xml` | Đăng ký service `exported=false`, `foregroundServiceType="specialUse"` + subtype. Không thêm quyền |
| `res/values/strings_quick_preview.xml` + `values-vi/strings_quick_preview.xml` (mới) | 4 chuỗi native: title/channel/hint đóng. Mặc định English, Việt ở values-vi (đúng quy tắc vàng #5); locale khác rơi về English qua resource resolution |
| `lib/features/quick_preview/quick_preview_gate.dart` (mới) | Máy quyết định thuần Dart `QuickPreviewGate.resolve` + tập đuôi `documentExtensions` (khớp Kotlin, có invariant test khoá) |
| `lib/features/quick_preview/quick_preview_channel.dart` (mới) | Client Dart: `show` (chặn trước ở Dart cho tệp ngoài nhóm/platform) / `dismiss`; nuốt `MissingPluginException`/`PlatformException` về `false` đúng khuôn `ScreenTranslateChannel` |
| `test/quick_preview/quick_preview_gate_test.dart` (mới) | Ba trạng thái + cold/iOS/ngoài nhóm |
| `test/quick_preview/quick_preview_channel_test.dart` (mới) | Messenger giả: giơ được/thiếu quyền/thu hồi giữa phiên/build cũ; khoá tên method + 4 khoá payload |
| `test/quick_preview/quick_preview_manifest_test.dart` (mới) | Invariant Manifest/Kotlin/MainActivity/plugin + trùng tập đuôi Dart↔Kotlin + chuỗi EN/VI (khuôn `incoming_file_open_test.dart`) |
| `.github/workflows/plan065_tests.yml` | Thêm paths `quick_preview` (push + PR) và 3 file test vào lane hồi quy |
| `.github/workflows/android-screen-translate-compile.yml` | Thêm file service mới vào danh sách biên dịch kotlinc (R stub tự sinh từ thư mục nên đủ chuỗi mới) |

**Không đụng**: logic dịch màn hình hiện có (chỉ thêm hai nhánh method vào
plugin), `IncomingFileRouter`/classifier, Rust/shim, `pdf_geometry.dart`.
Chi tiết tự soát đã bắt được trước khi push: tham chiếu cứng
`MainActivity::class.java` sẽ vỡ lane kotlinc-stub (chỉ biên dịch thư mục
screentranslate) ⇒ đổi sang `setClassName` theo tên lớp; hai edit nối
`ACTION_OPEN` vào `onCreate`/`onNewIntent` không vào được bản đầu ⇒ đã bổ
sung ở commit fix và kiểm chứng bằng grep.

Bốn lỗi CI bắt được ở các vòng đỏ trung gian (run-id mục 4) mà tự soát
không ra hết, đều đã sửa và xanh lại ở HEAD cuối:

1. Field `gestureDownY/gestureBaseY` chưa từng được khai báo (edit bị
   mất) ⇒ kotlinc unresolved + chuỗi lỗi operator trên `dy`.
2. `PdfRenderer.RenderMode`/`Page.RenderMode` đều không tồn tại ở API 36:
   chữ ký thật là `render(..., int)` với hằng
   `PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY` (đã tra tài liệu Android
   Developers chính thức trước vòng sửa thứ ba, không đoán nữa).
3. `QuickPreviewChannel.show/_boolCall` vẫn đọc `platformSupported` thật
   thay vì `_supported` nên seam test trên host VM không có tác dụng.
4. Test invariant của chính lát: extractor chỉ đọc nháy đơn (tập Kotlin
   `setOf("…")` thành rỗng) và hai chỗ `contains(...) == false` sai ngữ
   nghĩa matcher.

## 3. Nghiệm thu lát — ánh xạ sang prompt

| Yêu cầu prompt | Cách đạt | Bằng chứng |
|---|---|---|
| Invariant test Manifest/service + quyền | `quick_preview_manifest_test` nhóm 1–2 | CI lane plan065 (run-id mục 4) |
| Ba trạng thái: có quyền → thẻ + mở reader | Gate `showCard` + channel `show`=true; mở reader qua `ACTION_OPEN`→PSRC-222 (native, khoá token ở invariant) | gate/channel test + invariant nhóm 3 |
| Thiếu quyền → mở thẳng | Gate `openDirectly`; Kotlin `startFromActivity`=false; MainActivity chảy xuống đường cũ | gate/channel test + invariant |
| Thu hồi quyền giữa phiên → thẻ tự gỡ | Dart: quyết định lại `openDirectly`; native: detach-listener → `teardownSelf` (khoá token + nhánh teardown cạnh listener) | gate/channel test + invariant nhóm 2 |
| Thẻ kính glass token / không màu trần | Dart của lát không chứa màu nào (design_lint: không có vi phạm thuộc `quick_preview`); bề mặt thẻ là view native bán trong suốt (mục 1.3D) | design_lint chạy tay trong sandbox |
| i18n hai file | Không phát sinh chuỗi Dart hiển thị nào (gate/channel) — có invariant test khoá điều này; chuỗi hiển thị duy nhất là native EN mặc định + VI | invariant test nhóm 5 |
| Widget test theo khuôn | **Thay thế có ghi rõ**: thẻ không phải widget Dart (mục 1.3D) nên không có widget test; thay bằng gate thuần + channel test bao đúng ba trạng thái. Không dùng `scrollUntilVisible`/drag pixel vì không có màn Dart mới | — |
| Cổng thật QA máy thật | **NỢ QA** (mục 5) — không tuyên bố đạt | — |

Điểm xin quyền cho người dùng mới tìm tính năng: quyền
`SYSTEM_ALERT_WINDOW` là **cùng một quyền** với bong bóng dịch màn hình —
nơi xin hợp lệ duy nhất vẫn là thẻ Cài đặt bong bóng hiện có (đã có giải
thích + `requestOverlayPermission`). Lát này không thêm điểm xin quyền mới
và không tự xin bao giờ (INV 2); invariant test khoá việc service không
chứa `ACTION_MANAGE_OVERLAY_PERMISSION`.

## 4. Run-id và kết quả CI (đo trên `arena/112e14d0-in4up`)

HEAD code cuối của lát: `73da36a` (commit docs này nằm sau, không đổi code).

| Lane | Run | HEAD | Kết quả |
|---|---|---|---|
| PLAN-065 regression tests | `53317303455` | `73da36a` | ✅ success (dispatch tay đúng HEAD; gồm 3 file test `quick_preview`) |
| Android screen-translate Kotlin compile | `53315778595` | `73da36a` | ✅ success (kotlinc + android-36 + stub Flutter/R; gồm file service mới) |
| Design guard | `53313642913` | `8b57ac8` | ✅ success (`lib/**` không đổi sau run này — thay đổi còn lại chỉ 1 dòng hằng Kotlin) |
| App Analyze + Locale Test (wide oracle) | `53313642930` | `8b57ac8` | ❌ failure — duy nhất `test/cabin/cabin_vocab_bridge_test.dart:58` (date-bomb có từ trước, cùng dấu hiệu S4 report đã ghi trên các nhánh anh em; INV 7 cấm sửa trong lát) — không có test/analyze nào của `quick_preview` đỏ |

Các vòng đỏ trung gian đã sửa hết (bằng chứng của vòng lặp oracle, không
phải nợ): plan065 `53311988012` + kotlin `53311991805` (vòng 1),
kotlin `53313642908` (vòng 2 — RenderMode namespace). Log chi tiết từng
vòng đọc qua check-run annotations (log thô qua runner bị EOF như
skill `ci-red-debugging` đã ghi).

Sandbox không có Flutter/Android SDK/thiết bị (INV 6): Kotlin được biên
dịch thật bởi lane compile ở trên; Dart test chạy ở lane plan065. Cả hai
đều xanh ở HEAD code cuối — đó là toàn bộ bằng chứng máy móc của lát;
hành vi overlay trên máy thật vẫn là nợ QA mục 5.

## 5. Nợ QA máy thật (ghi rõ, không tuyên bố đạt)

1. **Overlay trên app khác thật**: mở PDF từ Gmail/Files/Zalo/Telegram khi
   In4Up đang chạy nền ⇒ thẻ hiện trên app nguồn, không lộ màn hình In4Up
   quá một nháy; vuốt lên vào đúng reader trang đầu; vuốt xuống/✕ tắt thẻ
   và app nguồn dùng tiếp bình thường. (Cổng thật của lát — bắt buộc cho
   integrator trước khi đóng S3.)
2. **BAL mở activity từ thẻ** trên Android 10–15: PendingIntent + opt-in
   `MODE_BACKGROUND_ACTIVITY_START_ALLOWED` (API 34+) có được miễn chặn
   trên máy thật/ROM phổ biến (Samsung/Xiaomi) không; đường dự phòng
   `startActivity` trực tiếp khi gửi PendingIntent hỏng.
3. **Thu hồi quyền giữa phiên trên máy thật**: đang giơ thẻ thì tắt
   "Hiển thị trên ứng dụng khác" trong Settings ⇒ thẻ tự gỡ, service dừng,
   lần mở file sau mở thẳng (không kẹt thẻ rỗng).
4. **PdfRenderer**: PDF nhiều trang/mã hoá/lớn ⇒ thumbnail trang đầu đúng
   hướng, không treo luồng UI, không rò rỉ `ParcelFileDescriptor`; tệp
   hỏng ⇒ thẻ vẫn hiện với nhãn đuôi.
5. **FGS `specialUse` + startForegroundService từ warm-intent**: không
   `ForegroundServiceStartNotAllowedException`/ANR khi intent tới lúc máy
   bận; thông báo foreground hiện đúng tên tệp, chạm thông báo cũng mở
   reader.
6. **Cold start không đổi hành vi**: tắt hẳn In4Up rồi mở PDF ⇒ vào reader
   thẳng như trước (không thẻ, không nháy lạ).
7. **Va chạm với bong bóng dịch màn hình**: cả hai overlay cùng tồn tại
   (bong bóng đang bật + thẻ file tới) — thứ tự lớp cửa sổ, vuốt thẻ không
   dính bong bóng; thu hồi quyền phải gỡ cả hai đúng khuôn cũ.
8. **Khoá máy/màn hình xoay/đổi cấu hình** khi thẻ đang nổi; process bị
   giết khi thẻ đang nổi rồi chạm thẻ (đường `onCreate` + pending payload).
9. **Play policy**: subtype `specialUse` của service mới cần mô tả nhất
   quán khi phát hành (dùng chung cơ chế đã khai cho bong bóng) — việc của
   hub lúc phát hành, ghi nhận ở đây.

## 6. Kết luận lát

Spike Bước 0 qua với phạm vi warm-intent (mục 1.3) và phần việc đã thi
công đúng phạm vi đó: một service thẻ trong lane overlay sẵn có, điểm chặn
một chỗ ở MainActivity, mở reader qua PSRC-222 cũ, thiếu quyền thì mở
thẳng. Lát chỉ được đóng khi (a) CI xanh ở HEAD cuối (mục 4) **và** (b) có
bằng chứng QA máy thật cho mục 5.1–5.3 tối thiểu — hoặc hub chốt chấp
nhận nợ QA này như các lát Phase 4 khác. Điều kiện (a) đã đạt ở HEAD code
cuối `73da36a`; điều kiện (b) chưa đạt — lát đang dừng ở trạng thái chờ
QA máy thật hoặc hub chốt chấp nhận nợ.
