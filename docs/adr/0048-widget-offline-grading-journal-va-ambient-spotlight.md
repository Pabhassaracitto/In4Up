# ADR-0048: Nhật ký Chấm điểm Ngoại tuyến từ Widget (`WidgetActionJournal`) & Cơ chế «Từ Đập Vào Mắt» (`Ambient Word Spotlight`)

- **Ngày:** 2026-11-25
- **Trạng thái:** ĐỀ XUẤT (`PLAN-054` trên `arena/fa7f6607-in4up`).
- **Liên quan:** `ADR-0001` (chuẩn hoá SM-2 một hàm duy nhất `SM2Algorithm.calculate`), `ADR-0002` (phân tầng ngôn ngữ & Rule #5), `ADR-0027` (chấm điểm flashcard không bắt buộc lật thẻ trước), `ADR-0040` (`WidgetSnapshot Mirror` `< 8 KB` không khởi chạy Flutter Engine).

## 1. Bối cảnh

Sau khi phát hành bộ 4 Home Screen Widgets trên Android & iOS (`PLAN-050` / `ADR-0040`, bản `1.31.0`), trải nghiệm thực tế cho thấy hai cơ hội lớn về khoa học trí nhớ và tâm lý hành vi người dùng:

1. **Ma sát «Mở màn hình lớn» trên Widget Vườn Trí Nhớ (`in4up_flashcard_srs`):**
   - Hiện tại, ngoài màn hình chính người dùng chỉ có thể bấm *Hiện nghĩa* và *Từ tiếp*, còn muốn đánh giá (*Chưa biết*, *Ôn sau*, *Đã thuộc / Xong không ôn*) thì bắt buộc mở toàn màn hình ứng dụng.
   - Theo mô hình hành vi Fogg ($B = MAP$) và hiệu ứng truy xuất chủ động (*Testing Effect* — Roediger & Karpicke, 2006), **90% nỗ lực thần kinh của một lượt ôn đã diễn ra ngay trong 1,5 giây người học nhìn từ ngoài màn hình chính và tự hỏi "Mình nhớ từ này chưa?"**. Việc ép mở ứng dụng toàn màn hình tạo rào cản năng lượng kích hoạt khiến người bận rộn lướt qua thay vì chốt kết quả ôn.
2. **Tần suất chạm mặt từ vựng tự nhiên (*Incidental Spaced Encounters*):**
   - Nghiên cứu thụ đắc từ vựng (Nation, 2001; Ebbinghaus; Zajonc, 1968) chỉ ra một từ cần **10–16 lần chạm mặt rải đều trong các ngữ cảnh/thời điểm khác nhau** để chuyển từ trí nhớ ngắn hạn sang nhận diện tức thì (*System 1 lexical access*).
   - Người dùng mở khoá và nhìn màn hình điện thoại **60–120 lần/ngày**, nhưng các widget nhiều thông tin tĩnh dễ gây hiện tượng «mù banner» (*habituation*). Cần một cơ chế **«Từ Đập Vào Mắt» (`Ambient Word Spotlight`)** có độ tương phản thị giác cao, tự xoay vòng từ vựng theo nhịp thời gian mà không tốn pin và không đòi hỏi thao tác mở app.

## 2. Quyết định kiến trúc

### 2.1. Nhật ký sự kiện ngoại tuyến hai chiều (`WidgetSrsJournal` `< 4 KB`) — Chấm điểm `< 3 ms` không bật Flutter Engine
- Giữ nguyên bất biến cốt lõi của `ADR-0040`: tiến trình Widget trên Android (`AppWidgetProvider`) và iOS (`In4UpWidgetsExtension`) **tuyệt đối không khởi tạo Flutter Engine, Hive hay SQLite**.
- Bổ sung một hàng đợi JSON phẳng, chỉ nối thêm (*append-only*, giới hạn tối đa `64` bản ghi / `< 4 KB`) lưu ngay trong `SharedPreferences` (`in4up_home_widgets_v1` → khoá `pending_srs_journal_v1`) trên Android và `UserDefaults(suiteName: "group.com.in4up.shared")` trên iOS:
  ```json
  {
    "eventId": "evt_1764043200123_v42",
    "wordId": "v_1763900112_8",
    "outcome": "again | later | mastered",
    "wasFlipped": true,
    "actedAtEpochMs": 1764043200123
  }
  ```
- **Cập nhật lạc quan tức thì (*Optimistic Local State*) tại tầng Native:**
  - Khi người dùng bấm **`[⏳ Ôn sau]` (`later`)** hoặc **`[✓ Đã thuộc]` (`mastered`)**: tầng Native lập tức đưa `wordId` vào tập `completedIds` của phiên snapshot hiện tại, **giảm ngay con số đến hạn trên huy hiệu (`12 → 11`)** trước mắt người dùng, lưu bước vừa làm vào ô `undoSlot` (1 bước hoàn tác an toàn), và chuyển sang thẻ kế tiếp.
  - Khi người dùng bấm **`[🔁 Chưa nhớ]` (`again`)**:
    - *Nhịp 1 (nếu thẻ đang úp nghĩa)*: **Tự động lật mở nghĩa + câu ví dụ ngay tại chỗ** và đổi nhãn nút thành *«Đã xem → Tiếp»* để người học thu nạp đáp án ngay lúc não vừa phát hiện khoảng trống tri thức (*Errorful Generation + Corrective Feedback* — Kornell, 2009).
    - *Nhịp 2 (khi nghĩa đã hiện)*: Ghi sự kiện `again`, đẩy thẻ xuống cuối vòng xoay ngắn hạn của widget để người dùng gặp lại sau vài thẻ, và sang từ tiếp theo.
- **Đối soát bất biến (*Idempotent Reconciliation*) khi App thức dậy:**
  - Mỗi khi ứng dụng khởi động hoặc chuyển sang `AppLifecycleState.resumed`, `HomeWidgetSrsReconciler` rút nguyên tử (*atomic drain*) danh sách `pending_srs_journal_v1` qua `MethodChannel('in4up/home_widget')`, khử trùng lặp theo `eventId`, áp dụng vào nguồn dữ liệu thật ở Dart, ghi nhận `LearningActivityKind.vocabulary` để giữ chuỗi ngày học (*Streak*), rồi phát lại `WidgetSnapshot` mới.

### 2.2. Bảo toàn Quy tắc vàng #2 (3 trục SM-2 `Hiểu · Nghe · Đọc` độc lập) & `ADR-0001`
- Mọi thao tác trên Widget màn hình chính là tương tác **thị giác – ngữ nghĩa (không phát âm thanh)**:
  - **`again` (*Chưa nhớ*)**: Gọi `SM2Algorithm.calculate(quality: 1)` (qua `WordEntry.reviewSkill`) cho trục **`Skill.understand`** (và `Skill.read` nếu đang đến hạn). **Tuyệt đối không sửa `listenData`**. Đồng thời nếu từ có trong `MemoryController` (`Vườn Trí Nhớ`), gọi `markIncorrect()`.
  - **`later` (*Nhớ · Ôn sau*)**: Gọi `SM2Algorithm.calculate(quality: 4)` cho trục **`Skill.understand`** (và `Skill.read` nếu đang đến hạn) để giãn lịch tự nhiên theo chuẩn `ADR-0001` (**không cộng gộp hay làm giả điểm `listenData`**). Đồng bộ `markCorrect()` bên `MemoryController` nếu có.
  - **`mastered` (*Đã thuộc / Xong không ôn*)**: Đánh dấu trường mở rộng tương thích ngược `DateTime? widgetRetiredAt` trên `WordEntry` (ẩn khỏi hàng đợi nhắc ôn tự động nhưng vẫn tra cứu/bật ôn lại được bất cứ lúc nào trong Kho từ vựng; đồng thời cập nhật `Skill.understand` & `Skill.read` với `quality: 5`), và gọi `markRetired()` (`+90 ngày`, `MemoryStage.bloom`) nếu từ có trong `MemoryController`.
- **Tách bạch «Chạm mặt thụ động» và «Truy xuất chủ động»:** Việc một từ tự động xoay qua Widget *Từ Đập Vào Mắt* chỉ tăng bộ đếm tiếp xúc thị giác (`glanceCount`) chứ **không tự nâng điểm SM-2**, tránh ảo tưởng thông thạo (*Illusion of Competence*).

### 2.3. Cơ chế «Từ Đập Vào Mắt» (`Word Spotlight`) xoay tự động 0% hao pin
- Mở rộng `WidgetSnapshot` (nâng `schemaVersion = 2`, tương thích ngược 100% với `v1`, giữ tổng dung lượng toàn gói **`< 8 KB`**) thêm danh sách gọn `spotlight` (`10–12` thẻ ưu tiên cao nhất theo trọng số: **Điểm mù / Hay quên 45% + Mới tra 48h qua 30% + Sắp phai 25%**).
- **Widget #5 độc lập (`WordSpotlightWidget` — Android `2×2` & `4×1`, iOS `systemSmall` + Lock Screen `accessoryRectangular` + StandBy)** thiết kế theo chuẩn **Apple HIG Dark Bento (`#090D16` / `#121826`)**:
  - Bố cục «Billboard 0,8 giây»: chữ từ vựng cỡ lớn (`22–26sp Bold`), phiên âm `/IPA/`, nghĩa ngắn gọn lộ diện ngay và sắc thái viền/nhãn theo lý do xuất hiện (*🔥 Hay quên · 🌱 Mới lưu · 💎 Sắp phai*).
  - **Tự xoay không tốn pin**:
    - *iOS `WidgetKit`*: `In4UpTimelineProvider` lập lịch sẵn `24` mốc `TimelineEntry` cách nhau mỗi `30 phút` trong ngày; hệ điều hành tự chuyển thẻ ở mức 0% CPU nền.
    - *Android `AppWidgetProvider`*: chọn chỉ số theo khe thời gian `(epochMinutes / 30 + manualOffset) % spotlight.size` kết hợp `updatePeriodMillis="1800000"` (30 phút chuẩn OS) — không dùng dịch vụ chạy ngầm hay `AlarmManager` đánh thức máy.
- **Tích hợp tuỳ chọn trên Thanh Tìm Kiếm `4×1` (`Quick Bar Ambient Hint`)**: tận dụng ô tìm kiếm sẵn có trên màn hình chính để hiện luân phiên `🔍 <từ> — <nghĩa ngắn>` (có công tắc bật/tắt trong màn cài đặt Widget).

## 3. Hệ quả

- **Được:** Người học giải quyết gọn 5–15 từ đến hạn ngay trong các khoảng nghỉ 3–5 giây ngoài màn hình chính mà không cần mở ứng dụng; đồng thời nhân tần suất gặp từ khó/từ mới lên 20–40 lần/ngày một cách tự nhiên.
- **Ràng buộc giữ vững:** Tuân thủ tuyệt đối 5 Quy tắc vàng (`AGENTS.md`), hệ màu & vùng chạm **Apple HIG Design System (`PR #223`)**, không thêm bất kỳ package ngoài nào vào `pubspec.yaml`, và giữ nguyên độ an toàn trên Android 14/15 (`targetSdk 35`) cùng iOS `15.0+`.
