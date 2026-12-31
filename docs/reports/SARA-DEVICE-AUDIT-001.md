# SARA-DEVICE-AUDIT-001 — Kết quả rà soát tĩnh

> **HUB tiếp nhận báo cáo lịch sử THƯ-17 / PR #360:** nội dung dưới đây là
> kết quả rà tĩnh tại SHA `55614c4`, không phải chứng nhận trạng thái hiện tại
> hay QA thiết bị. PR #353 đã đóng sau khi code liên quan được nhập chọn lọc;
> các mốc PR/CI bên dưới là ghi chép tại thời điểm báo cáo. Đường cache/activity
> và log ScreenTranslate cần điều tra riêng tại issue #417; chưa kết luận rò rỉ.
> Báo cáo không phê duyệt triển khai Sara ngoài ứng dụng.

- **Thư:** `docs/Bangiao/THU-17-SARA-DEVICE-AUDIT-001.md`
- **Phạm vi:** đối chiếu thiết kế và code đã land với câu hỏi của Owner trong PR #353. Rà soát tĩnh; không sửa code sản phẩm, không triển khai tính năng mới.
- **Mốc code được rà:** nhánh HUB `arena/01a0251e-in4up`, SHA `55614c44318dbef0d1e1cd546555fbd0cdfc99b8`. Đây là mốc nền audit, **không phải** SHA của nhánh báo cáo.
- **Mốc nhánh báo cáo trước khi thêm file này:** `arena/e646cd32-in4up` tại HEAD `f502c7302fe531836205877874068b546e38bb44`; khi đó thay đổi chỉ là dấu nhận/tiến độ (`37b401a`, `f502c73`), không có code sản phẩm. SHA commit chứa báo cáo được ghi ở PR #353 comment và PR #360 sau khi push.
- **PR liên quan:** #353 còn mở. Theo comment của HUB trên PR, phần code đã được tích hợp vào beta tại `1958bdbb` và tag `1.40.2-Beta` ở `ab0cf1f`; QA máy thật vẫn chưa kiểm. Báo cáo này sẽ được tóm tắt/link trong thread #353, không mở cuộc audit thứ hai.
- **QA thiết bị thật:** **CHƯA KIỂM**. Môi trường này không có Flutter SDK/ADB và không kết nối thiết bị; không có phép đo lifecycle/permission thực tế.

## Kết luận ngắn

Tại mốc `55614c4`, Sara được triển khai như **linh vật trong Flutter app**: `MainShell` đặt `MascotStreamerDock`/`MascotBubble` trong `Stack`, còn `MascotBubbleVisibility` điều khiển cổng hiển thị. Đây là overlay của widget tree/app, **không phải** cửa sổ Android nằm trên ứng dụng khác, và tự nó không chứng minh app chạy hay Sara còn hiện sau khi đóng UI.

Sara có một số đường đọc **nội dung trong app có phạm vi rõ**: khi người dùng mở chat Sara từ PDF Reader, `PdfReaderScreen._openSara` gắn `MascotLiveDocument` vào phiên tài liệu đang mở; OCR (nếu khả dụng) rasterize trang PDF hiện tại rồi gọi `OcrService`, còn đoạn PDF được chọn có thể làm ngữ cảnh. Android `ACTION_PROCESS_TEXT` cũng có thể chuyển **đoạn người dùng chủ động bôi chọn** từ app khác vào luồng từ điển/dịch. Hai đường này không phải đọc toàn bộ màn hình hệ điều hành.

Trong các đường dẫn đã rà, **chưa thấy** native Sara service/window, Android `AccessibilityService`/notification listener, hay wiring Sara tới MediaProjection/OCR của **màn hình app khác**. Vì vậy không có cơ sở để nói Sara hiện đọc màn hình khác hoặc tiếp tục chạy ngoài app.

Android có capability hệ điều hành ở feature riêng: ScreenTranslate (overlay + consent chụp màn hình theo phiên, OCR/dịch khi người dùng thao tác) và Cabin (capture **âm thanh phát lại**, không phải ảnh màn hình). Đó không phải capability của Sara. Prompt hội đồng device-wide nói “đã có sẵn các khối” là giả thuyết kiến trúc; code xác nhận các khối nằm ở lane riêng, không có Context Bus ScreenTranslate→Sara. **Không suy từ overlay ScreenTranslate hoặc capture Cabin ra quyền/khả năng Sara.**

| Nền tảng/luồng | Đã triển khai (tại mốc audit) | Đề xuất / tài liệu | Chưa kiểm / giới hạn |
|---|---|---|---|
| **Android — Sara trong app** | Bong bóng `MainShell`/`Stack`, cổng visibility; từ PDF Reader có phiên Sara với OCR trang PDF đang mở theo lệnh trong app và ngữ cảnh đoạn được chọn. | Prompt device-wide đề xuất Sara “ra thiết bị”. | Không tìm thấy Sara `Service`/OS overlay, Accessibility/notification listener hay nối ScreenTranslate→Sara. Nền/đóng UI/OS kill/force-stop chưa thử máy thật. |
| **Android — ScreenTranslate (riêng)** | Native foreground service, `SYSTEM_ALERT_WINDOW`, MediaProjection consent theo phiên, `ImageReader`/OCR/dịch; capture frame theo thao tác bong bóng. Có xử lý stop/revocation, loại trừ package và phát hiện `FLAG_SECURE`. | Không phải thiết kế hay quyền của Sara. | Chưa thử permission/revocation/lifecycle máy thật. Loại trừ package/`FLAG_SECURE` không thay thế consent, cũng không chứng minh không rò rỉ hay không lưu text downstream. |
| **Android — Cabin / text selection (riêng)** | Cabin có playback-audio capture với consent/service riêng, không phải screen capture. `ACTION_PROCESS_TEXT` nhận đoạn text người dùng đã chọn để tra cứu/dịch. | Không phải Sara device-wide. | Đoạn được chọn không đồng nghĩa đọc toàn màn hình; Cabin không cấp Sara quyền audio/screen. Lifecycle Cabin chưa thử máy thật. |
| **iOS — Sara** | Flutter UI trong app dùng chung; các plist đã rà có WidgetKit metadata. | Không có cơ sở hứa overlay hoặc background capture tương đương Android. | Trong phạm vi path rà không thấy Sara screen-capture service, Share Extension hay ReplayKit; chưa build/run/kiểm iPhone. WidgetKit không phải cửa sổ overlay liên tục. |
| **Windows — Sara** | Flutter UI trong app. Có Cabin window/overlay riêng, không phải Sara. | ScreenTranslate có tài liệu W0/spike Windows (`windows_screen_translate_*`, `scripts/qa/screen_translate_windows_spike.ps1`), chưa phải feature app/Sara đã nghiệm thu. | Không thấy Sara OS window/capture path; chưa chạy spike hay QA desktop trong audit này. |
| **Linux — Sara** | Flutter UI trong app. | ScreenTranslate có spike/scripts OCR Linux và tài liệu kế hoạch; không phải feature Sara. | Không thấy Sara OS overlay/capture path trong các file đã rà; chưa chạy app/spike trên desktop thật. |
| **Web — Sara** | Flutter UI trong trang/app. | Chưa thấy quyết định triển khai Sara device-wide cho Web. | Không thấy Sara browser/OS screen-capture path trong source đã quét; chưa chạy browser QA. |
| **Kế hoạch chung** | PLAN-053/ADR-0041 mô tả assistant trong shell và các pha. | `PROMPT_COUNCIL_I4U_MASCOT_DEVICE_ASSISTANT.md` tự ghi V0/V1 schema-first, “chưa qua hội đồng”; ADR-0099 vẫn `proposed`. | Không coi prompt/draft là runtime evidence hoặc quyền mở rộng. Có lệch tài liệu: PLAN-053 gọi ADR-0041 `proposed` ở đầu trong khi file ADR-0041 ghi `accepted`; Owner/HUB nên reconcile trạng thái, nhưng D1 vẫn chỉ overlay trong MainShell. |

## Phát hiện riêng tư trong lane ScreenTranslate (không phải Sara)

Permission MediaProjection là đồng ý **cho capture màn hình theo phiên**; nó không tự chứng minh người dùng đồng ý lưu kết quả OCR hoặc gửi nội dung lên cloud. Trong code hiện tại, `_translateBlock` của ScreenTranslate gọi `TranslationService.translateText(...)` không override tham số:

- `skipCache` mặc định `false`; pipeline dịch thành công gọi `TranslationCache.put`, ghi **bản dịch** vào SharedPreferences. Key chứa digest MD5 rút gọn từ source text/ngôn ngữ/engine; giá trị lưu là bản dịch, không phải raw screenshot.
- `recordActivity` mặc định `true`; translation service gửi stable hash của cặp ngôn ngữ + source text sang `LearningActivityService` để ghi hoạt động. Hash không phải raw text, nhưng đây vẫn là dấu vết bền vững liên kết với một lần dịch.
- Cache-hit `debugPrint` có thể in tối đa 30 ký tự source; một số nhánh lỗi ScreenTranslate cũng `debugPrint` thẳng OCR block. Chưa xác minh log retention/production behavior trên thiết bị.
- `TranslationService` có thể dùng network engine theo routing/settings và trạng thái mạng khi không ở offline-only. Audit này không xác minh từng payload/provider. **Không coi system prompt MediaProjection là consent cloud.**
- Static scan các đường ScreenTranslate đã rà không thấy ghi frame thành file rõ ràng; đây không phải chứng minh đầy đủ rằng mọi frame/text đều bị discard.

Đây là rủi ro cần HUB/Owner quyết định trước khi dùng ScreenTranslate trên nội dung nhạy cảm, và là rào chắn bắt buộc nếu sau này đề xuất Context Bus cho Sara. Chỉ thử với text vô hại; không dùng màn hình bí mật. Nếu yêu cầu là “không lưu/không gửi theo mặc định”, cần một task riêng xác định no-cache/no-activity/no-content-logs và consent riêng trước network route; báo cáo này **không sửa code** và không xác nhận hành vi đó đã có.

## Luồng quyền & lifecycle

### Sara hiện có — trong app

```text
Người dùng mở In4Up
  → Flutter MainShell dựng Stack + MascotBubble
  → cổng visibility/settings quyết định hiện hay ẩn
  → controller/facade xử lý các thao tác trong ngữ cảnh app
  → app vào background / UI đóng / route bị tháo
      → widget lifecycle không còn là cửa sổ hệ điều hành độc lập
      → Sara không được giả định còn chạy hoặc còn thấy được
  → OS thu hồi tiến trình
      → tiến trình và widget mất; chỉ khôi phục state nếu có logic riêng đã thiết kế/kiểm
  → Android force-stop
      → app bị người dùng dừng cưỡng bức; không coi là “ẩn UI” hay nền hợp lệ,
        không giả định service tự chạy lại cho đến khi user mở app
```

Đây là mô hình an toàn để mô tả ranh giới, không phải kết quả đo lifecycle của Sara trên thiết bị. `SaraIdleBlinkDriver` chỉ đăng ký/tiếp tục nhịp blink khi lifecycle `resumed`; bằng chứng này không cho biết mọi tác vụ khác hoặc facade AI sẽ hoạt động khi app nền.

### Android ScreenTranslate — chỉ để tách riêng quyền, không phải Sara

```text
User chủ ý bật ScreenTranslate trong UI
  → kiểm tra/cấp quyền overlay SYSTEM_ALERT_WINDOW
  → khi bắt đầu phiên: mở system MediaProjection consent riêng
  → consent được cấp → native foreground service giữ projection/display trong phiên
  → user bấm bong bóng → lấy frame → OCR → pipeline dịch → hiển thị kết quả
  → user bấm Stop trên notification / OS gửi MediaProjection onStop
      → dừng capture, gỡ overlay, dừng engine/service
  → overlay bị thu hồi
      → stopEverything(), gỡ overlay/service, báo lý do
  → app UI đóng / task rời / OS kill
      → kết quả phụ thuộc service, Android/OEM và đường khởi tạo; chưa đo trên máy
  → force-stop
      → không được hứa START_STICKY có thể vượt force-stop hoặc tự khởi lại
```

`SYSTEM_ALERT_WINDOW` (vẽ cửa sổ) và MediaProjection consent (chụp màn hình) là hai grant khác nhau. Notification permission/foreground-service restrictions cũng là concerns riêng theo Android version. Chỉ xin quyền cho hành động người dùng chủ ý bật; giải thích rõ, có cách dừng nhìn thấy được; nếu grant mất thì fail closed—dừng capture và bỏ overlay. **Thiếu MediaProjection consent thì không capture; capture consent không thay consent riêng cho lưu hoặc gửi text OCR ra network.**

### Privacy boundaries / việc cần thiết nếu sau này đề xuất Sara device-wide

- Giữ ScreenTranslate opt-in, tách biệt khỏi Sara; user action rõ ràng cho mỗi capture/session, chỉ xử lý frame theo thao tác, không âm thầm polling. Sara OCR PDF hiện có chỉ gắn vào phiên PDF đang mở, còn `ACTION_PROCESS_TEXT` chỉ nhận đoạn đã chọn.
- Không lưu màn hình/source OCR hoặc gửi lên mạng/mô hình nếu chưa có consent cụ thể, dễ hiểu và có thể rút lại. Không lấy permission Accessibility như lối tắt để đọc nội dung.
- Mặc định từ chối/che nội dung nhạy cảm (`FLAG_SECURE`, password/keyboard/banking) và dừng an toàn khi quyền bị thu hồi, token hết hiệu lực, service lỗi hoặc user nhấn Stop.
- Cần đánh giá retention/logging, dữ liệu gửi ra ngoài, platform policy, foreground notification, pin/nền, khả năng tắt rõ ràng, và threat model; đây là gate trước thiết kế/triển khai chứ không phải điều đã nghiệm thu.
- Mọi capability Sara ngoài app cần thư/card quyết định mới; báo cáo này không cấp quyền mở rộng implementation.

## Lifecycle matrix (khả năng code vs kiểm chứng)

| Sự kiện | Sara hiện có | Android ScreenTranslate (riêng) | QA máy thật |
|---|---|---|---|
| App foreground/resumed | Bong bóng trong MainShell; blink driver gắn `resumed`. | Có thể bật rõ ràng từ UI; quyền overlay và consent capture là độc lập. | Chưa kiểm. |
| App đưa xuống nền | Không có bằng chứng Sara/service riêng tiếp tục. | Service foreground có thể tách khỏi UI theo thiết kế Android; implementation có `START_STICKY` ở một số nhánh, nhưng không bảo đảm mọi OEM. | Chưa kiểm. |
| Đóng UI / vuốt task khỏi Recents | Không biến widget overlay thành OS overlay. | Có service; lượt rà không thấy `onTaskRemoved` trong ScreenTranslateService. Không kết luận task removal chắc chắn tiếp tục/dừng capture nếu chưa thử đúng OS/version/OEM. | Chưa kiểm. |
| OS giết process | Sara trong tiến trình mất; không có bằng chứng Sara được restore thành background assistant. | Android có thể xử lý restart theo service/start mode, nhưng projection consent/token có giới hạn; trạng thái cần consent mới/khởi tạo lại tùy nhánh và OS. Không hứa capture được resume. | Chưa kiểm. |
| User force-stop | Không tự chạy xuyên force-stop. User mở app lại mới bắt đầu UI flow. | Không xem `START_STICKY` là cách vượt force-stop. Khi mở lại, cần kiểm trạng thái và consent mới; không tái dùng token cũ. | Chưa kiểm. |
| User tắt overlay / OS thu hồi overlay | Sara in-app visibility chỉ là UI setting; không phải quyền OS. | `onOverlayRevoked` gọi dừng hẳn service và báo lỗi. | Chưa kiểm. |
| User dừng chia sẻ / MediaProjection thu hồi | Sara không sở hữu projection. | `MediaProjection.Callback.onStop` giải phóng projection, gỡ overlay, đặt lý do `capture_lost` và báo user. | Chưa kiểm. |

## Đề xuất thử nghiệm Android nhỏ nhất (chỉ cho lane ScreenTranslate hiện có)

Dùng một máy Android thật + app beta đã tích hợp; ghi model máy, Android/API level, OEM, build/SHA, battery policy và timestamp. Dùng trang demo vô hại chỉ có một câu mẫu, **không** dùng tin nhắn, app ngân hàng, mật khẩu hay dữ liệu cá nhân.

1. Mở ScreenTranslate từ app. Bật riêng quyền overlay; xác nhận trước consent chưa có frame/OCR. Ghi lại chính xác màn giải thích và thao tác user.
2. Bắt đầu phiên, chấp nhận system MediaProjection prompt; bấm bong bóng một lần để dịch câu mẫu. Xác nhận foreground notification và capture chỉ sau thao tác. Dùng offline-only trong lần smoke test này; nếu kiểm network riêng thì chỉ dùng text giả, consent rõ và không dùng nội dung nhạy cảm.
3. Nhấn Stop ở notification: xác nhận bong bóng/capture dừng, không còn frame mới. Bật lại, bắt đầu phiên mới.
4. Thu hồi riêng MediaProjection qua system UI/notification: xác nhận `onStop` fail-closed và yêu cầu session mới. Sau đó kiểm overlay grant bị thu hồi riêng: xác nhận service dừng/gỡ overlay và giải thích cách phục hồi.
5. Đưa app xuống Home rồi mở lại; đóng task từ Recents rồi mở app; sau đó kiểm OS process kill bằng phương pháp QA được hỗ trợ. Mỗi lần ghi rõ capture có dừng hay được tái khởi tạo; không coi giữ service là tự động cho phép dùng token capture cũ.
6. Cuối cùng force-stop trong Android Settings, xác nhận app/service không tự khởi động. Mở app bằng tay, kiểm trạng thái grant, rồi chỉ khi user chủ ý bắt đầu mới xin consent MediaProjection mới. Phân biệt rõ kết quả force-stop với Home, Recents và OS kill.
7. Lặp lại với một app demo `FLAG_SECURE` và package loại trừ để xác nhận không hiển thị/giữ/dịch nội dung; nếu bất kỳ frame nào lọt qua, dừng test và ghi incident, không ghi lại nội dung nhạy cảm.

Ghi nhận tối thiểu mỗi bước: action, timestamp, notification/overlay state, callback/error, service/process state quan sát được và kết quả “dừng / tiếp tục / cần consent mới”; chỉ lưu metadata QA, không lưu screenshot/source text. Phạm vi thử nghiệm không xác nhận behavior của Sara trên Android, không xác nhận iOS parity và không được coi là permission/privacy certification.

## Nguồn / đường dẫn rà soát chính

**Code tại `55614c44318dbef0d1e1cd546555fbd0cdfc99b8`:**
- Sara in-app: `lib/screens/main_shell.dart`; `lib/features/mascot/mascot_bubble_visibility.dart`; `lib/features/mascot/widgets/mascot_bubble.dart`; `lib/features/mascot/lipsync/widgets/sara_idle_blink_driver.dart`; `lib/features/pdf_reader/pdf_reader_screen.dart::_openSara`; `lib/features/mascot/mascot_live_document.dart`.
- Android ScreenTranslate riêng: `android/app/src/main/AndroidManifest.xml`; `android/app/src/main/kotlin/com/in4up/screentranslate/ScreenTranslateService.kt`; `ScreenCaptureRequestActivity.kt`; `ScreenTranslatePlugin.kt`; `lib/features/screen_translate/screen_translate_controller.dart`; `screen_translate_entrypoint.dart`; `screen_translate_prefs.dart`.
- Android Cabin riêng: `android/app/src/main/kotlin/com/in4up/cabin/CabinSystemAudioService.kt`; `CabinSystemAudioPlugin.kt`; `lib/features/cabin/services/`.
- Text người dùng chọn: `lib/features/dictionary/services/process_text_router.dart`; Android `dictionary/` native path. Đây là `ACTION_PROCESS_TEXT`, không đọc toàn màn hình.
- Privacy downstream: `lib/features/screen_translate/screen_translate_controller.dart::_translateBlock`; `lib/features/translation/translation_service.dart`; `lib/features/translation/cache/translation_cache.dart`; `lib/services/learning_activity_service.dart`.
- iOS: `ios/Runner/Info.plist`; `ios/In4UpWidgets/Info.plist`.

**Tài liệu/ý tưởng:** `docs/plans/PLAN-053-linh-vat-ai-i4u.md`; `docs/adr/0041-linh-vat-ai-assistant-overlay-intent-registry.md`; `docs/adr/0099-linh-vat-render-2d-default-3d-ondemand.md`; `PROMPT_COUNCIL_I4U_MASCOT_DEVICE_ASSISTANT.md`; `docs/project/KANBAN.md` (MASCOT cards); `docs/plans/windows_screen_translate_plan.md`; `docs/plans/windows_screen_translate_w0_adr_draft.md`; `scripts/qa/screen_translate_linux_spike.sh`; `scripts/qa/screen_translate_tesseract_spike.py`. Tài liệu/prompt/spike là định hướng hoặc thử nghiệm, không phải bằng chứng runtime. Có lệch trạng thái ADR-0041 giữa PLAN-053 và file ADR; Owner/HUB nên reconcile trước khi coi các ý tưởng device-wide là quyết định đã phê duyệt.

## Kết quả kiểm tra và giới hạn xác minh

- Rà soát static `git grep` toàn repo cho `AccessibilityService`, `BIND_ACCESSIBILITY_SERVICE`, `NotificationListenerService`, ReplayKit, `getDisplayMedia` và các API capture desktop: không thấy Sara/accessibility screen-reading path trong source đã quét. Windows/Linux có spike/plans riêng; không thấy bridge sang Sara. Đây là negative search có giới hạn, không phải chứng minh hình thức không tồn tại.
- Xác nhận lane ScreenTranslate, Cabin, PDF OCR in-app và `ACTION_PROCESS_TEXT` riêng như mô tả trên.
- `python3 tool/hop_thu.py --kiem-thu --tep docs/Bangiao/THU-17-SARA-DEVICE-AUDIT-001.md`: **OK**, thư hợp lệ. `git diff --check`: **OK**.
- **Local:** không chạy Flutter analyze/tests/build hay Android device test vì sandbox không có Flutter SDK/ADB/thiết bị. Lifecycle/permission/visual QA máy thật: **CHƯA KIỂM**.
- **GitHub CI tự chạy trên report commit `6fbc91b8` (PR #360):** App Analyze + Locale Test run `48965127964` **SUCCESS, 8/8 jobs**; trong đó `Analyze full app`, `MASCOT-001/002`, `Screen translate tests`, build web và các regression jobs đều thành công. `build` run `48965123722` pass. PR identity sau khi khai đúng mã/nhánh run `48965682431` pass; nam-châm run `48965682489` pass.
- **Cổng còn đỏ:** Design guard `48965127928` và Docs stats guard `48965127918` thất bại ở bước README stats. Tái hiện cục bộ bằng `python3 tool/refresh_readme_stats.py --check`: chỉ báo `README.md` thiếu/sai version `1.40.2+47`; base HUB cũng có `pubspec.yaml` `1.40.2+47` nhưng README không ghi version này. Diff task chỉ thêm receipt/report docs, không sửa README. Theo THU-17 và quyền sở hữu file nam-châm, không tự sửa README; do đó không tuyên bố toàn CI xanh và PR vẫn để draft/chờ HUB xử lý cổng.
- Các CI test pass không thay cho kiểm tra lifecycle, quyền, retention/logging hay dữ liệu trên thiết bị thật; các mục đó vẫn **CHƯA KIỂM**.
