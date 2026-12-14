# I4U Cabin Live — rà soát UI hiện tại và đề xuất giao diện Apple HIG

- **Ngày:** 2026-12-11
- **Phạm vi:** đọc `LiveCabinScreen`, `SttsCabinService`, caption/session model, Cabin UI tests và các quyết định Apple HIG của repo.
- **Mục tiêu:** giữ năng lực Cabin đã có, giảm tải thiết lập khi đang nghe, làm trạng thái/điều khiển dễ hiểu trên điện thoại và thích ứng tốt với tablet/desktop.
- **Trạng thái:** audit + đề xuất; P0 transport và một phần P1/P3 đang được triển khai. Đã tách cấu hình khỏi vùng live, chỉnh nhãn mode và làm rõ thao tác xóa transcript; responsive/widget QA và các pha Review/AI chưa hoàn tất.

## Hình dung giao diện đề xuất

![Live Studio theo Apple HIG: transcript ưu tiên, trạng thái cố định, dock Pause/End, cài đặt trong sheet](i4u-cabin-live-apple-hig-wireframe.svg)

[🔎 Mở wireframe SVG](i4u-cabin-live-apple-hig-wireframe.svg)

## Kết luận điều hành

Cabin hiện tại có nền nghiệp vụ tốt nhưng **một màn hình đang gánh quá nhiều tầng điều khiển**. UI vừa chứa cặp ngôn ngữ, ba chế độ xem, nguồn mic/system audio, overlay, engine STT, engine dịch, đọc bản dịch, ghi/lưu, mở phiên cũ, copy và xóa lịch sử. Khi đang nghe, gần như toàn bộ phần cấu hình vẫn chiếm chỗ trước transcript.

Thiết kế nên chuyển thành **hai trạng thái không gian rõ ràng — Chuẩn bị và Đang nghe — cộng một màn Review sau buổi**. Trong trạng thái nghe, transcript là nội dung chính; nguồn/ngôn ngữ/trạng thái được thu gọn thành một dải tĩnh; thao tác dừng/tạm dừng luôn rõ; tùy chỉnh sâu nằm ở “Cài đặt phiên”. Các mục AI refinement chỉ là trạng thái/đề xuất trong nội dung, không tạo thêm một thanh công cụ cạnh tranh.

Áp dụng Apple HIG theo hướng thích ứng với Flutter/Android/Windows: hierarchy đơn giản, native-feeling controls, vùng chạm tối thiểu 44 logical points khi khả thi, Dynamic Type, VoiceOver/Semantics, tương phản đủ, chrome kính chỉ làm nền cho thanh điều hướng — không phủ kính lên chữ dài. Đây là tinh thần HIG bền vững; không sao chép hiệu ứng bề mặt mới nhất một cách máy móc.

## Điểm mạnh hiện có — cần bảo toàn

| Điểm mạnh | Bằng chứng hiện tại | Thiết kế mới phải giữ |
|---|---|---|
| Nguồn âm thanh linh hoạt | Mic và system audio, chọn rõ nguồn; hỗ trợ Android/Windows theo capability; overlay là tùy chọn riêng | Chọn được nguồn trước phiên, thấy rõ nguồn đang dùng; không xin quyền overlay nếu không cần |
| Hỗ trợ ASR đa dạng | Engine hệ thống và Sherpa/offline; báo thiếu model, nêu model phù hợp, không tự đổi ngôn ngữ âm thầm | Trạng thái engine và khả dụng dễ hiểu; fallback phải xin xác nhận |
| Cặp ngôn ngữ và đổi chiều | Chọn nguồn/đích, swap; có khóa khi một số capture đang chạy | Giữ thao tác đổi cặp dễ tìm, nhưng chuyển sâu vào phần setup khi live |
| Ba cách xem caption | 1 chữ / 1 dòng / toàn bộ; transcript đầy đủ có timestamp và badge partial/final/translated | Giữ Focus, Caption và Transcript, nhưng gọi tên đúng năng lực thực tế |
| Bản dịch có thể nghe lại | Nút phát lại theo caption và bật/tắt đọc dịch | Giữ TTS/dubbing; cảnh báo feedback âm thanh phải rõ và dễ tìm |
| Có thao tác sửa nội dung | Caption final có edit/delete; copy; ghi journal phiên; session review/save/recovery | Duy trì khả năng sửa/xóa và provenance; hành động phá hủy phải diễn đạt đúng phạm vi |
| Chú trọng lỗi thiết bị và riêng tư | Banner lỗi, cảnh báo headphone, thông báo phiên dừng nền, kiểm quyền/model | Giữ thông báo hành động được; không làm các trạng thái quan trọng biến mất hoặc bị chồng |
| Nền kỹ thuật chín hơn mockup | recorder/journal, pause/stop, flush caption, bounded store, widget ngoài app và nhiều unit/contract test | UI mới phải là lớp trình bày; không được viết lại audio/STT lifecycle để đổi layout |

## Điểm yếu UX và phát hiện cụ thể từ code

### 1. “Bức tường cấu hình” chiếm đầu màn hình

`LiveCabinScreen.build()` đặt `_buildLanguageAndModeBar()` trước vùng nội dung, bọc trong `ConstrainedBox(maxHeight: màn hình × 0.42)` và scroll. Header gồm cặp ngôn ngữ, swap, ba display mode, nguồn mic/system, overlay, lưu ý source, engine STT, engine dịch. Trên màn hình thấp, phần transcript bị đẩy xuống; người dùng phải cuộn cấu hình trước khi xem nội dung.

**Đề xuất:** sau khi bắt đầu, thu gọn toàn bộ lựa chọn sâu thành dải session-summary và một sheet. Chỉ giữ ngôn ngữ/source đủ để biết “đang nghe gì”.

### 2. Mật độ thao tác chưa đạt tỉ lệ touch-first

Nút ngôn ngữ dùng `vertical: 8` cộng chữ 13sp; mode chip và engine chip chỉ padding dọc 6px; một số hàng vì vậy có chiều cao hữu hiệu khoảng 26–36 logical px trước khi xét font scaling — nhỏ hơn mục tiêu chạm 44. Các nhãn trong chip 11–12sp cố định.

**Đề xuất:** vùng hit-test tối thiểu 44×44 logical points cho điều khiển chính/phụ; chữ lấy theo theme và Dynamic Type, không ép kích thước cứng ở chrome chính. Có thể giữ icon/label hình ảnh nhỏ hơn nếu hit target bao quanh đủ lớn.

### 3. Tên chế độ “1 Chữ” hứa quá năng lực đang hiển thị

`_buildOneWordView()` lấy token cuối của `activeCaption.sourceText` (`lastWhere`) nhưng lại đặt toàn bộ `translatedText` của caption cạnh đó. Đây không phải word alignment/karaoke đồng bộ; câu dịch không chỉ về từ cuối.

**Đề xuất:** tạm đổi nhãn thành **Focus** hoặc **Từ cuối** và mô tả chính xác hành vi; chỉ gọi “Từng từ” sau khi có word timestamps/translation alignment đã xác minh.

### 4. Nút trung tâm chưa diễn đạt nhất quán lúc pause/starting

`_buildBottomControlBar()` tính `isListening = isListening || isStartingSystemAudio`, không tính `isPaused` và không biểu lộ start của mic chung. Khi paused, nút lớn chuyển về màu/nút bắt đầu (mic/audio icon) trong khi nút phụ hiện Resume. Đây là hai tín hiệu mâu thuẫn; chạm nút chính chạy nhánh start thay vì nhánh Stop.

**Đề xuất:** state machine UI minh bạch: `Chuẩn bị → Đang xin quyền/Khởi động → Đang nghe ↔ Tạm dừng → Đang chốt phiên → Review`. Nút chính và nhãn đổi theo state. `Stop` luôn chốt buổi; `Resume` luôn là resume; start đang chờ có spinner và chặn double tap. Thêm contract/widget tests cho transition này trước thiết kế polish.

### 5. Trạng thái “đang thu” chưa đủ bền vững/thấy được

REC/timer nằm trong AppBar và phụ thuộc `sessionRecorder`; Live badge chủ yếu xuất hiện trong card; cảnh báo headphone tự ẩn sau 4 giây. Khi màn hình cuộn/đổi mode/thu nhỏ, khó thấy cùng lúc nguồn, thời lượng, pause, trạng thái lưu âm thanh và tạm mute khi TTS.

**Đề xuất:** một Session Status Bar nhỏ, sticky dưới AppBar: chấm trạng thái **kèm chữ**, thời lượng, nguồn (Mic/System), badge `Văn bản`/`Âm thanh đang lưu`, và pause/feedback state. Không dùng màu/nhịp pulse làm tín hiệu duy nhất. Cảnh báo ảnh hưởng tính đầy đủ capture tồn tại đến khi được hiểu/dismiss; thông báo thân thiện không quan trọng có thể tự biến mất.

### 6. AppBar đang trộn điều hướng, lưu trữ và lệnh phá hủy

AppBar có record/settings, mở phiên đã lưu, copy tất cả, xóa lịch sử; tất cả đứng ngang hàng về độ ưu tiên. `clearHistory()` theo code chỉ xóa `_history`, `_captionRecorders`, active caption và deduper ở service; handler không yêu cầu xác nhận. Không thấy nó gọi xóa session trong `CabinSessionStore`, do vậy nhãn “Xóa lịch sử” có thể khiến người dùng nghĩ bản ghi/journal bền cũng đã xóa.

**Đề xuất:** AppBar = tên phiên/đóng hoặc back + `•••`; đưa Saved sessions, Copy/Export và thao tác xóa vào danh sách/More. Tách **xóa khỏi màn hình hiện tại** khỏi **xóa phiên đã lưu**; hiển thị phạm vi và xác nhận/Undo thích hợp. Trước khi giữ/bỏ hành vi hiện tại, kiểm tra hợp đồng product với owner.

### 7. Danh sách transcript nhiều nút nhỏ trên từng caption

`_buildTranscriptCard` cho edit, delete, replay, copy. Một số icon có tooltip/16px nhưng padding/constraints được đặt bằng 0; trên touch target có thể nhỏ và cạnh tranh với nội dung. Mọi thẻ có dải trạng thái/bốn icon kể cả khi người dùng chỉ muốn đọc.

**Đề xuất:** body card chỉ có source, translation, timecode và trạng thái; primary inline action là phát lại (nếu có audio/TTS). Edit/copy/delete vào context menu hoặc nút “Thêm” có hit target đạt chuẩn. Cung cấp nhấn giữ/menu cho desktop, không bắt buộc swipe.

### 8. Cấu hình session và trạng thái nội dung chưa có phân lớp

Nhiều nguồn/engine/translation settings đều đặt cạnh live actions. Khi đổi engine/ngôn ngữ, một số path có thể stop/restart; người dùng cần biết setting nào áp dụng ngay, setting nào chỉ áp dụng buổi sau. Các banner model/permissions cũng chiếm cùng không gian với nội dung.

**Đề xuất:** `Cài đặt phiên` sheet chia nhóm có mô tả ngắn và biểu thị “áp dụng sau khi bắt đầu” vs “đổi sẽ khởi động lại”. Lỗi cần action hiện inline trong status sheet; không stack nhiều banner kéo dài.

### 9. Chưa thấy UI test bảo vệ hierarchy/state chính

`test/cabin/cabin_system_ui_i18n_test.dart` bảo vệ literal nguồn/overlay và locale, nhưng rà thư mục `test/cabin` chưa thấy bộ widget test pin đầy đủ layout/state của `LiveCabinScreen` như compact header, paused primary button, empty/listen/review states, accessible targets. Service/model có nhiều test tốt; UI vẫn là rủi ro hồi quy.

## Hướng thông tin kiến trúc mới

### A. Trước phiên — “Chuẩn bị”

Chỉ hiển thị những quyết định cần để bắt đầu:

1. Cặp ngôn ngữ — nút swap — text nhãn **Nghe bằng** / **Hiển thị bằng**.
2. Nguồn âm thanh `Micro` / `Âm thanh từ ứng dụng` (chỉ hiện tùy platform); giải thích quyền/capture trước khi Start.
3. Nút `Cài đặt phiên` mở sheet: engine ASR + trạng thái model, engine dịch, chế độ Focus/Caption/Transcript, đọc dịch, overlay, lưu văn bản/âm thanh.
4. CTA **Bắt đầu nghe** là nút chính duy nhất; model/quyền thiếu thì giải quyết ngay trong flow, không để người dùng bắt đầu vào trạng thái không thể chạy.

### B. Đang nghe — “Live Studio”

```text
┌────────────────────────────────────────────────────┐
│ Cabin Live                              [•••]      │
│ ● ĐANG NGHE  00:18:42 · Mic · Văn bản đã lưu       │
│ VI  →  EN       [Cài đặt phiên ▾]                   │
├────────────────────────────────────────────────────┤
│ TRANSCRIPT                                           │
│                                                     │
│ 00:18:31  ĐÃ CHỐT · ĐANG DỊCH                      │
│ “Lời gốc đã nhận dạng…”                             │
│ “Bản dịch hiện tại…”                                │
│ [Rà AI: chưa bật] [Sửa] [Phát lại]                 │
│                                                     │
│ 00:18:39  ĐANG NHẬN                                 │
│ “Partial hiện hành…”                                │
│                                                     │
├────────────────────────────────────────────────────┤
│ [Tạm dừng]              [Kết thúc buổi]             │
└────────────────────────────────────────────────────┘
```

- Trên iPhone: source/translation xếp theo chiều dọc, nội dung cuộn trong một vùng; dải trạng thái và controls không cuộn mất.
- Trên iPad/desktop ngang: có thể dùng hai cột Source | Translation hoặc transcript và panel `Insight`; giữ cùng thứ tự đọc/keyboard navigation khi thu về một cột.
- Khi AI review bật, gắn badge `Đề xuất AI · chưa duyệt` trên đúng caption; không tô cả transcript như đã xác nhận. Tap mở compare; Stop dẫn tới “Rà và đối chiếu / Xem transcript / Lưu buổi”.
- Không hiển thị đồng thời waveform, transcript, gợi ý Tipiṭaka và settings như 4 cột trên điện thoại. Mỗi thời điểm có một công việc chính.

### C. Sau phiên — Review

Không đóng ngay vào danh sách. Dùng một completion screen gọn: thời lượng, số caption, audio/text được lưu hay không; nút **Review transcript**, **Rà AI rồi so sánh** (chỉ khi user đã bật/đồng ý), **Lưu buổi** và **Xong**. Bản review AI dùng thiết kế trong `I4U-CABIN-AI-TRANSCRIPT-REVIEW.md`.

## Bố cục thanh điều khiển theo precedent Apple HIG của repo

Repo đã chốt ADR-0055 về 5-slot toolbar `≥44pt` ở tab Đọc/Nghe và ADR-0069 về Calm Bento. Cabin có đặc thù ghi âm nên không sao chép y nguyên transport bar của player; dùng tối đa 5 vị trí tĩnh, primary controls tách rõ:

- **Primary dock** (2 nút): `Tạm dừng / Tiếp tục` và **`Kết thúc buổi`** (dừng/flush/review). Nút kết thúc không nằm sau dấu ba chấm.
- **Cụm phụ/•••:** `Cài đặt phiên`, `Focus / Caption / Transcript`, `Đọc dịch`, `AI rà`, `Phiên đã lưu`, `Sao chép/Xuất`; thao tác tùy ngữ cảnh.
- Khi chưa bắt đầu: thay dock bằng một CTA **Bắt đầu nghe**; không hiển thị Pause/Stop vô hiệu hóa như thể session đang chạy.
- Khi `starting`, giữ CTA ở trạng thái loading/disabled và vẫn có lối thoát/hủy nếu quyền đang mở; khi `paused`, CTA phải ghi `Tiếp tục`, Stop vẫn hiện; khi `stopping`, khóa lệnh trùng và thông báo đang chốt.

## Nguyên tắc Apple HIG / nền tảng

1. **Hierarchy:** một tiêu đề, một trạng thái live, một nội dung chính, một cặp action chính; advanced controls theo progressive disclosure.
2. **Tap & text:** vùng điều khiển chạm rộng khoảng ≥44×44 logical points, Dynamic Type/zoom, không dùng font 11–12sp làm nội dung quan trọng, hỗ trợ landscape/split view.
3. **Materials:** nếu dùng `AppleGlassSurface`, chỉ dùng cho AppBar/dock như lớp chrome có tint/contrast ổn định; card transcript dùng nền đọc dễ, không kính trong suốt nhiều tầng phía sau chữ.
4. **Semantic color:** màu chỉ hỗ trợ; mọi trạng thái đi cùng label/icon/semantics. Chấm đỏ/green phải phân biệt được khi không nhìn màu; pulse tắt/giảm theo accessibility/reduced motion.
5. **Controls:** dùng segmented control native-feeling cho Focus/Caption/Transcript; switch có nhãn đầy đủ và state; destructive action đặt trong menu có phạm vi rõ, dùng confirmation/Undo theo độ hậu quả.
6. **Accessibility:** TalkBack/VoiceOver đọc đúng `Đang nghe, 18 phút 42 giây, Mic, văn bản đã lưu`; touch target và focus order; transcript selection/edit có label; hỗ trợ font scale cao và contrast.
7. **Responsive:** iPhone portrait là baseline; compact/landscape không được cắt CTA; tablet/desktop dùng vùng trống cho panel phụ, không phóng to các chip nhỏ.
8. **Respect platform:** iOS có thể dùng native material/blur vừa đủ; Android/Windows dùng cùng hierarchy nhưng không giả lập control của iOS đến mức xa lạ. Không xây thương hiệu dựa trên hiệu ứng Glass mà bỏ accessibility.

## Thứ tự sửa hợp lý

| Pha | Việc | Lý do |
|---|---|---|
| P0 — Pin state contracts | Test idle/starting/listening/paused/stopping/error/review; sửa ngữ nghĩa nút chính khi paused và start loading; pin clear history scope | Tránh làm đẹp nhưng state sai; chạm vào audio lifecycle cần test trước |
| P1 — Information hierarchy | Tách `Setup` khỏi `Live`; gấp engine/model/source nâng cao vào session sheet; giảm header live | Lấy lại diện tích transcript, giảm cognitive load |
| P2 — Primary dock | 44pt+, Pause/Resume và Stop/Finish có semantics rõ; trạng thái timer/privacy/capture bền vững | Thao tác trọng yếu luôn tìm thấy |
| P3 — Caption card + mode names | Dọn thao tác phụ; rename “1 Chữ” thành Focus cho đúng; test cỡ chữ/transcript dài | Tăng độ đọc và sửa sai ít rủi ro |
| P4 — AI review & source insight | Gắn trạng thái đề xuất đúng dòng; completion/review screen; Tipiṭaka panel chỉ ở chế độ chọn | Tích hợp feature mới mà không làm toolbar phình |
| P5 — iPad/Desktop polish | Split view, keyboard/hover, window resize, safe areas | Mở rộng đa nền tảng sau khi phone flow ổn định |

## Tiến độ triển khai (2026-12-11)

- **P0 — transport controls:** đã thêm `CabinControlState` contract và unit tests cho idle/error, listening/translating/speaking, paused và starting. Nút chính là Stop cả khi paused (không còn vô tình gọi Start); nút phụ đổi Pause/Resume, trạng thái khởi động khóa thao tác trùng và có nhãn truy cập.
- **P1 — hierarchy (một phần):** màn hình đang nghe thu gọn cấu hình thành session summary; settings đầy đủ mở trong sheet; khóa đổi nguồn/engine/ngôn ngữ nguồn trong lúc capture. Trên màn hẹp, cặp ngôn ngữ và nguồn âm thanh xếp thành hàng riêng, nút settings dùng icon có tooltip.
- **P2/P3 — phone transcript:** Flutter screen đã chuyển thao tác phụ của caption vào menu trên màn hẹp; `CabinExpandableCaptionText` thu gọn song ngữ hai dòng với một nút mở/thu gọn chung. AppBar giữ lối vào Cài đặt lưu phiên; Phiên đã lưu vẫn truy cập trực tiếp trên màn rộng và trong menu phụ trên điện thoại.
- **Chưa QA Flutter:** Flutter/Dart SDK không có trong môi trường hiện tại; unit/widget tests đã được thêm nhưng chưa thực thi.
- **P3 (một phần):** mode `1 Chữ` đổi thành **Từ cuối** (English: Focus), `1 Dòng` thành **Phụ đề**, `Toàn bộ` thành **Bản chép lời**; overflow gộp Saved/Copy/Clear và xóa transcript yêu cầu xác nhận với phạm vi rõ, không xóa phiên/bản ghi bền vững.
- **Chưa hoàn tất:** widget/viewport QA và transition thật cần chạy trên Flutter; stopping/review, status bar bền vững, dọn caption cards, AI review và tablet/desktop chưa xong.

## Acceptance / kiểm chứng

- Widget tests chụp bố cục ở viewport 320×568, 390×844, iPad portrait/landscape, desktop narrow; không có overflow, CTA không bị bàn phím/banner che.
- Test state: idle; start pending permission/model; live; TTS speaking/mute; pause/resume; stop flush partial; stop with save/review; failure/recovery. Kiểm tra nút/label/semantics đúng với service state.
- Thử font scale 1.0/1.3/2.0, VoiceOver/TalkBack, contrast, reduce motion; mọi điều khiển có hit target đủ rộng.
- Transcript 0 / 1 / 100+ câu; caption partial dài, hai ngôn ngữ, RTL, locale dài; danh sách không nhảy khi stream.
- QA thật Android và Windows cho system capture; iOS mic path riêng, không hứa system audio cross-app nếu platform không hỗ trợ.
- Giữ nguyên toàn bộ Cabin tests về capture, session, persistence, storage failure, i18n, overlay, TTS isolation.

## Tài liệu và code đã rà

- `lib/features/cabin/screens/live_cabin_screen.dart` (AppBar, `_buildLanguageAndModeBar`, `_buildOneWordView`, `_buildOneLineView`, `_buildFullTranscriptView`, `_buildTranscriptCard`, `_buildBottomControlBar`).
- `lib/features/cabin/services/stts_cabin_service.dart` (`CabinState`, `startCabin`, pause/stop, `clearHistory`, caption journal).
- `lib/features/cabin/models/cabin_caption.dart`, `cabin_session.dart`.
- `test/cabin/cabin_system_ui_i18n_test.dart`, các test session/capture/review trong `test/cabin/`.
- `docs/adr/0055-apple-hig-read-listen-5-slot-controls.md`, `docs/adr/0069-apple-hig-understand-remember-design2.md`, `docs/plans/PLAN-057-apple-hig-read-listen-controls.md`, `docs/adr/0039-cabin-system-audio.md`, `docs/adr/0061-cabin-local-record-and-replay.md`.
