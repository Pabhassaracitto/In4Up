# PLAN-054: Đánh giá Nhanh «Không Mở Màn Hình Lớn» trên Widget Vườn Trí Nhớ & Hệ sinh thái «Từ Đập Vào Mắt» Tăng Tần Suất Chạm Từ

> **Trạng thái:** Đề xuất chờ xác nhận (`proposed`) · **Nhánh làm việc:** `arena/fa7f6607-in4up` (đã rebase trên `arena/01a0251e-in4up` @ `12fb224` — bản `1.31.0`).
> **Định danh:** `PLAN-054` · **ADR kiến trúc:** [`ADR-0048`](../adr/0048-widget-offline-grading-journal-va-ambient-spotlight.md) · **Kế thừa:** [`PLAN-050`](./PLAN-050-home-screen-widgets.md) (`ADR-0040`), `ADR-0001` (SM-2 chuẩn), `ADR-0027` (chấm không bắt buộc lật thẻ), Hợp đồng **Apple HIG Design System** (`PR #223`).

---

## 1. Phân tích Chuyên sâu: Tâm lý Phản ứng Người dùng · Khoa học Trí nhớ · Thiết kế Tương tác Vi mô

### 1.1. Vì sao «chỉ bấm Tiếp hoặc phải mở màn hình lớn» làm rơi rụng 70% cơ hội ghi nhớ?
1. **Rào cản Năng lượng Kích hoạt (*Activation Energy* — Мо hình Fogg $B = MAP$):**
   - Người dùng cầm điện thoại lên **60–120 lần/ngày** trong những khe thời gian siêu ngắn (**2–6 giây**: chờ thang máy, chờ tin nhắn, mở máy xem giờ).
   - Trong khe 3 giây đó, mắt họ nhìn thấy từ vựng trên Widget *Vườn Trí Nhớ* và não **đã tự động thực hiện phép thử truy xuất** (*"Ủa từ này mình biết nghĩa rồi!"* hoặc *"Quên mất nghĩa là gì rồi!"*).
   - Theo **Hiệu ứng Truy xuất Chủ động (*Testing Effect* — Roediger & Karpicke, 2006)**, chính khoảnh khắc 1,5 giây tự vấn đó mới tạo ra **90% giá trị củng cố khớp thần kinh**, chứ không phải giao diện toàn màn hình. Khi Widget bắt họ mở «màn hình bự» mới ghi nhận được câu trả lời, bộ não cảm nhận đó là một «cam kết phiên học 5 phút» → phản xạ tự nhiên là **lướt bỏ qua**.
2. **Định luật Hick (*Hick's Law*) & Tâm lý Phản xạ 3 Trạng thái Thực tế:**
   - Ngoài màn hình chính nhỏ hẹp, bày 5–6 nút chấm điểm kiểu Anki cổ điển (*Again / Hard / Good / Easy / Bury / Suspend*) gây **tê liệt quyết định** (*choice paralysis*) và dễ bấm nhầm bằng ngón cái.
   - Thực tế tâm lý khi lướt mắt qua một từ trên màn hình chính chỉ có **đúng 3 phản xạ tự nhiên, dứt khoát**:
     1. **«🔁 Chưa nhớ» (`Again`)**: *"Chưa bật ra nghĩa ngay — cho mình xem nghĩa liền và nhắc lại sớm nhé."*
     2. **«⏳ Ôn sau» (`Good / Later`)**: *"Nhớ nghĩa rồi, nhưng chưa chắc 100% — cứ hẹn ôn lại theo nhịp giãn cách."*
     3. **«✓ Đã thuộc» (`Mastered / Done`)**: *"Từ này mình nắm chắc trong lòng bàn tay rồi — xong, không cần hiện nhắc ôn nữa!"*
   - Kèm **1 lưới an toàn tâm lý («↩ Hoàn tác» 1 chạm)**: xoá bỏ hoàn toàn nỗi sợ bấm nhầm nút *Đã thuộc* khi thao tác nhanh bằng một tay ngoài màn hình chính.

### 1.2. Khoa học «Từ Đập Vào Mắt» (*High-Salience Incidental Encounters*): Biến 80 lần mở máy thành 80 nhịp thấm từ
1. **Quy luật 10–16 Lần Chạm Mặt Phân Tán (*Spaced Lexical Encounters* — Paul Nation, 2001; Ebbinghaus):**
   - Một từ mới không thể thuộc sâu chỉ nhờ 1 lần tra từ điển hay 1 buổi nhồi thẻ. Não cần **bắt gặp từ đó lặp đi lặp lại một cách tự nhiên ở nhiều thời điểm khác nhau trong ngày** (*Incidental Priming & Perceptual Fluency*) trước khi việc nhớ nghĩa trở thành phản xạ tức thời (*System 1*).
2. **Chống «Mù Banner» (*Banner Blindness & Habituation*) bằng Hiệu ứng Cô lập Von Restorff:**
   - Nếu một widget nhồi quá nhiều thanh tiến độ, tiêu đề nhỏ và giữ nguyên 1 từ suốt cả ngày, chỉ sau 48 giờ hệ thống thị giác ngoại vi sẽ coi widget đó như «hình nền tĩnh» và lờ đi hoàn toàn.
   - Để từ vựng thật sự **«đập vào mắt» ngay trong 0,8 giây mở khoá máy** mà vẫn thanh lịch chuẩn **Apple HIG Calm Bento**:
     - **Tỷ lệ chữ Billboard (1 Từ làm Vua):** Từ vựng cỡ lớn **22–28sp Đậm** (`#F8FAFC`) đứng giữa khoảng thở thoáng trên nền tối phân lớp (`#090D16` → `#121826`), đi kèm **nghĩa cốt lõi súc tích lộ diện ngay bên dưới** (không bắt bấm mới thấy ở chế độ *Đập vào mắt*, vì mục tiêu là liên kết *Mặt chữ ↔ Nghĩa* trong nửa giây liếc mắt!).
     - **Nhãn Sắc thái Ký ức (*Memory Salience Tag*):** Thay đổi điểm nhấn màu theo *lý do não cần chú ý từ này ngay lúc này*:
       - 🔥 **Cam Hổ Phách (`#FFB300` — *Hay quên / Điểm mù*)**: từ người dùng từng bấm *Chưa nhớ* hoặc đang ở vùng `blindSpot`.
       - 🌱 **Xanh Ngọc (`#66BB6A` — *Mới gặp hôm nay*)**: từ vừa tra/lưu trong 24–48 giờ qua (cửa sổ vàng củng cố trí nhớ sau mã hoá).
       - 💎 **Xanh Lam (`#2196F3` — *Sắp phai*)**: từ đến sát ngưỡng đường cong quên Ebbinghaus.
     - **Tự xoay từ theo nhịp 30 phút (0% hao pin):** Mỗi lần người dùng cầm máy lên sau một quãng nghỉ, một từ khác trong rổ trọng tâm đã tự động xuất hiện — kích hoạt sự tò mò vi mô (*Micro-Novelty*) mỗi lần mở máy!

---

## 2. Thiết kế Trải nghiệm & Bố cục Chi tiết (2 Trụ cột Sản phẩm)

### Trụ cột A: Nâng cấp Widget «Vườn Trí Nhớ» (`4×2` Android & `systemMedium` / `systemSmall` iOS) — Đánh giá Nhanh Tại Chỗ

#### A1. Luồng tương tác «0 mở app — 2 nhịp thông minh»
```text
┌──────────────────────────────────────────────────────────────────┐
│ 🌱 VƯỜN TRÍ NHỚ                       [↩ Hoàn tác] [12 đến hạn ▸]│ ← Bấm huy hiệu mở phiên lớn
│                                                                  │
│  ephemeral   /ɪˈfɛmərəl/                     (Chạm thân thẻ để   │
│  "Fame in the internet age is ephemeral."     lật nghĩa 👁)      │
│  Hiểu ●●○   Nghe ●○○   Đọc ●●○                                   │
│                                                                  │
│  ┌──────────────┐   ┌──────────────┐   ┌──────────────────────┐  │
│  │ 🔁 Chưa nhớ  │   │  ⏳ Ôn sau   │   │     ✓ Đã thuộc       │  │ ← 3 nút tương tác trực tiếp!
│  └──────────────┘   └──────────────┘   └──────────────────────┘  │
└──────────────────────────────────────────────────────────────────┘
```

- **Chạm vào vùng thân thẻ (`box_srs_card_body`)**: Lật qua lại giữa *Câu ví dụ / Gợi ý ẩn* ↔ *Nghĩa đầy đủ* ngay trên màn hình chính (như hiện có, không mở app).
- **Chấm thẳng không cần lật trước (kế thừa triết lý `ADR-0027`)**:
  - Nếu nhìn thấy `ephemeral` và đã biết rõ nghĩa: bấm ngay **`[⏳ Ôn sau]`** hoặc **`[✓ Đã thuộc]`** trong **1 chạm duy nhất**! Huy hiệu trên góc giảm tức khắc `12 → 11` (phản hồi thành tựu tức thời *Immediate Dopamine Feedback*) và chuyển ngay sang từ kế tiếp.
- **Nhịp «Sư phạm Thông minh» khi bấm `[🔁 Chưa nhớ]`**:
  - **Trường hợp 1 — Thẻ đang úp (người dùng chưa thấy nghĩa):**
    - Thay vì nhảy sang từ khác khiến người học ấm ức vì chưa kịp biết nghĩa là gì, Widget **lập tức lật hiện nghĩa + ví dụ nổi bật** và đổi nút đầu thành **`[Đã hiểu → Tiếp]`** (đồng thời đánh dấu trạng thái `Chưa nhớ`). Người học nhìn nghĩa 1–2 giây rồi chạm nhẹ để qua thẻ kế!
  - **Trường hợp 2 — Thẻ đã lật sẵn nghĩa:**
    - Ghi nhận ngay `Chưa nhớ`, đưa từ này xuống cuối hàng đợi ngắn hạn trên Widget (để lát nữa gặp lại kiểm tra lần nữa!) và chuyển sang từ tiếp theo.
- **Nút nhỏ `[↩]` (Hoàn tác 1 bước)**:
  - Xuất hiện gọn cạnh huy hiệu số từ đến hạn ngay sau khi vừa chấm một thẻ. Bấm `[↩]` khôi phục lại đúng thẻ vừa chấm và cộng trả lại số đếm đến hạn — an tâm tuyệt đối khi bấm nhanh bằng một tay.
- **Bấm vào huy hiệu `[12 đến hạn ▸]`**: Vẫn mở thẳng phiên ôn chuyên sâu đầy đủ âm thanh/vuốt thẻ trong ứng dụng khi người dùng rảnh muốn ngồi học dài.

---

### Trụ cột B: Hệ sinh thái «Từ Đập Vào Mắt» (`Ambient Word Spotlight`) — Nhân 10× Tần suất Gặp Từ

Kết hợp **3 bề mặt chạm mắt tự nhiên** (người dùng dùng 1 hoặc cả 3 tuỳ thích, không một thông báo đẩy làm phiền nào):

#### B1. Widget Mới #5: «Từ Đập Vào Mắt» (`Word Spotlight` — Android `2×2` & `4×1`, iOS `systemSmall` + Lock Screen + StandBy)
Thiết kế tối giản chuẩn **Billboard Thị Giác 0,8 Giây** trên nền **Apple HIG Dark (`#090D16` / `#121826`)**:

```text
   [Cỡ nhỏ 2×2 / systemSmall]                  [Cỡ dải ngang 4×1 / 4×2]
┌──────────────────────────────┐    ┌─────────────────────────────────────────────────────┐
│ 🔥 Hay quên           👁 ×6  │    │ 🔥 HAY QUÊN · 👁 ×6                        [↻] [✓]  │
│                              │    │  serendipity  /ˌsɛrənˈdɪpɪti/                       │
│  serendipity                 │    │  → cơ duyên tình cờ may mắn                         │
│  /ˌsɛrənˈdɪpɪti/             │    └─────────────────────────────────────────────────────┘
│                              │
│  cơ duyên tình cờ may mắn    │
│                     [↻] [✓]  │
└──────────────────────────────┘
```
- **Mặc định «Lộ nghĩa tức thì» (`Glance Mode`)**: Từ lớn + IPA + Nghĩa ngắn gọn hiện đồng thời để mỗi lần mở khoá máy nhìn giờ (0,8 giây, 0 thao tác chạm), mắt tự khắc chụp trọn cặp *Từ ↔ Nghĩa*. (Có tuỳ chọn đổi sang chế độ *«Ẩn nghĩa gợi tò mò — chạm để lộ»* trong Cài đặt Widget cho người thích tự đoán).
- **2 nút vi chạm góc dưới**:
  - **`[↻]`**: Đổi ngay sang từ «đập vào mắt» kế tiếp nếu muốn lướt thêm.
  - **`[✓]`**: Đánh dấu *Đã thuộc* ngay lập tức để nhường suất hiển thị «đất vàng» cho từ khó khác!
- **Chạm vào chữ từ vựng**: Mở thẳng thẻ chi tiết / phát âm của đúng từ đó trong In4Up (`in4up://dict?w=...` hoặc chi tiết kho từ).
- **Màn hình khoá iOS (`accessoryRectangular` & StandBy ngang đầu giường)**: Hiển thị từ cỡ lớn + nghĩa ngắn trên Màn hình khoá, tự động đổi từ mỗi **30 phút** thông qua `WidgetKit Timeline` (24 mốc/ngày, **0% pin**).

#### B2. Tận dụng «Đất Vàng Có Sẵn»: Gợi Từ Luân Phiên ngay trên Thanh Tìm Kiếm `4×1` (`Quick Bar Spotlight Hint`)
- Trên Widget **Thanh Lệnh Nhanh (`4×1`)** mà người dùng ghim cố định ở trang chính, ô tìm kiếm hiện tại chỉ để dòng tĩnh `"Tra từ điển In4Up..."`.
- Khi bật công tắc *«Hiện từ vựng gợi nhớ trên ô tìm kiếm»* (mặc định **Bật** khi kho có từ cần nhớ):
  - Ô tìm kiếm hiển thị tinh tế: **`🔍 serendipity · cơ duyên tình cờ`** (tự xoay từ mỗi 30 phút!).
  - **Không tốn thêm dù chỉ 1 pixel diện tích màn hình chính**, nhưng mỗi lần người dùng nhìn vào màn hình để bấm Ghi âm, OCR hay Dịch màn hình, từ vựng tự động «đập vào mắt» thêm hàng chục lần/ngày!
  - Bấm vào ô tìm kiếm vẫn mở ngay màn Tra từ điển tức thì như cũ (kèm 1 chip nhỏ gợi ý xem nhanh từ `serendipity` nếu người dùng tò mò).

#### B3. Thuật toán Tuyển chọn «Rổ Từ Đập Vào Mắt» (`SpotlightSelector` — Thuần Dart)
Không lấy ngẫu nhiên vô hồn (vì ngẫu nhiên sẽ bốc trúng từ dễ người dùng đã biết thừa), mà chấm điểm ưu tiên thông minh từ `VocabularyProvider`:
1. **Nhóm 1 — 🔥 Điểm mù & Hay quên (45% suất):** Từ vừa bị chấm *Chưa nhớ* hoặc có `MasteryZone.blindSpot` / `accuracy < 0.5`.
2. **Nhóm 2 — 🌱 Mới thu hoạch 48h qua (30% suất):** Từ người dùng vừa tra từ điển, bôi đậm khi Đọc PDF/Văn bản, hoặc lưu từ bài Nghe trong 2 ngày gần nhất — giai đoạn não dễ rơi rụng nhất nếu không gặp lại!
3. **Nhóm 3 — 💎 Sắp phai theo đường cong quên (25% suất):** Từ đang đến hạn hoặc sát hạn ôn nhất.
- Tự động **loại trừ 100%** mọi từ người dùng đã bấm **`[✓ Đã thuộc]`** (`widgetRetiredAt != null`).

---

## 3. Kiến trúc Kỹ thuật & Bảo toàn Các Quy tắc Vàng (`AGENTS.md`)

### 3.1. Nhật ký Chấm điểm Ngoại tuyến `< 3 ms` (`ADR-0048`) — Không bật Flutter Engine
- **Tại tầng Native (`HomeWidgetStore.kt` & `WidgetStore.swift`)**:
  - Ghi sự kiện vào mảng JSON `pending_srs_journal_v1` (tối đa 64 sự kiện, `< 4 KB`) trong `SharedPreferences` / App Group `UserDefaults`.
  - Duy trì bộ lọc cục bộ `optimisticCompletedIds` + `lastUndoAction` để giao diện Widget phản hồi **trong `< 3 ms`**, giảm ngay số từ đến hạn và chuyển thẻ mượt mà ngay cả khi máy đang bật chế độ máy bay hoặc app đã đóng hoàn toàn.
- **Tại tầng Dart (`HomeWidgetSrsReconciler`)**:
  - Khi ứng dụng mở hoặc `resumed`, gọi `MethodChannel('in4up/home_widget').invokeMethod('drainSrsJournal')` (đọc & xoá nguyên tử).
  - Áp dụng từng sự kiện bất biến (*idempotent* theo `eventId`) vào `VocabularyProvider` và `MemoryProvider.controller` (nếu từ đồng thời nằm trong Vườn nhớ), ghi nhận `LearningActivityService.instance.record(LearningActivityKind.vocabulary)` để **tự động giữ lửa Streak ngày học**, rồi đẩy bản `WidgetSnapshot` mới chứa đợt từ kế tiếp xuống Native!

### 3.2. Bảo toàn Tuyệt đối Quy tắc Vàng #2 (3 Kỹ năng SM-2 `Hiểu · Nghe · Đọc` Tách biệt)
| Nút trên Widget | Hành vi trên `WordEntry` (`VocabularyProvider` — `ADR-0001`) | Hành vi trên `MemoryItem` (`Vườn Trí Nhớ`, nếu có) | Tác động lên `listenData` (Kỹ năng Nghe) |
|---|---|---|---|
| **🔁 Chưa nhớ** (`again`) | Chấm `SM2Algorithm.calculate(quality: 1)` cho `understandData` (và `readData` nếu đang đến hạn) | `markIncorrect()` (ôn lại sau 1 giờ) | **Giữ nguyên 100%** (vì người dùng chưa nghe âm thanh) |
| **⏳ Ôn sau** (`later`) | Chấm `SM2Algorithm.calculate(quality: 4)` cho `understandData` (và `readData` nếu đang đến hạn) → giãn lịch tự nhiên 1d → 6d → $I \times EF$ | `markCorrect()` (tăng bậc mầm cây) | **Giữ nguyên 100%** |
| **✓ Đã thuộc** (`mastered`) | Gán trường additive `widgetRetiredAt = now` (ẩn khỏi hàng đợi nhắc ôn tự động, có thể bật lại bất kỳ lúc nào trong Kho từ) + cập nhật `understandData` & `readData` (`quality: 5`) | `markRetired()` (`MemoryStage.bloom`, hẹn `+90 ngày`) | **Giữ nguyên 100%** (không làm giả điểm Nghe!) |
| **👁 Chạm mắt thụ động** (*Spotlight*) | Tăng bộ đếm tiếp xúc `glanceCount` (additive) để hiển thị `👁 ×N` | Không đổi lịch | **Không tự ý nâng điểm SM-2** (tránh ảo tưởng thuộc bài) |

### 3.3. Tuân thủ Hợp đồng **Apple HIG Design System (`PR #223`)** & **Rule #5 (8 Ngôn ngữ)**
- **Bảng màu đồng bộ toàn hệ thống**: Cập nhật nền và thẻ của toàn bộ bộ Widget Android (`res/drawable/bg_widget_*.xml`) & iOS (`In4UpWidgetTheme`) sang đúng hệ phân lớp **Apple HIG Dark**: `bgBase` (`#090D16`), `surfaceElevated` (`#121826`), `surfaceModal` (`#1C2436`), viền mảnh `1dp` (`#12FFFFFF` / `#24FFFFFF`), màu ngữ nghĩa `success` (`#66BB6A`), `warning` (`#FFB300`), `danger` (`#EF5350`), `accentRead` (`#2196F3`) — xoá sạch mã màu tím-đen cũ.
- **Vùng chạm & Cỡ chữ**: Mọi nút trong màn cài đặt Flutter ≥ `44×44pt`, `fontSize >= 11sp` (vượt cổng `read_listen_understand_owner_requests_test.dart`); nút trên Widget Native cao `34–38dp` tách khoảng rõ ràng chống bấm nhầm.
- **Đa ngôn ngữ Rule #5**: Toàn bộ nhãn mới (*Chưa nhớ, Ôn sau, Đã thuộc, Hoàn tác, Từ đập vào mắt, Hay quên, Mới lưu, Sắp phai...*) được dịch đầy đủ cho **8 locale ưu tiên** (`en, hi, zh, zh_TW, si, my, th, ja`) trong `tool/priority_native_pack.json` + sinh lại `generated_priority_native_pack.dart` + `strings_widgets.xml` 9 thư mục ngôn ngữ Android.

---

## 4. Lộ trình Triển khai Gọn & Kiểm chứng CI (4 Pha)

| Pha | Hạng mục | Tệp chính dự kiến | Cổng kiểm chứng |
|---|---|---|---|
| **P1** | **Lõi Thuần Dart (`ADR-0048`)**: Mở rộng `WordEntry` (`widgetRetiredAt`, `glanceCount` tương thích ngược), `WidgetSrsJournalEvent`, `SpotlightSelector`, nâng cấp `WidgetSnapshot` v2 (`< 8 KB`) & `HomeWidgetSrsReconciler`. | `lib/models/word_entry.dart`, `lib/providers/vocabulary_provider.dart`, `lib/features/home_widgets/models/*`, `lib/features/home_widgets/services/*` | Unit test thuần Dart kiểm công thức SM-2 3 kỹ năng, đối soát idempotent, hoàn tác, chọn từ Spotlight & trần `< 8 KB`. |
| **P2** | **Android Native**: Nâng cấp `FlashcardSrsWidgetProvider` (3 nút *Chưa nhớ / Ôn sau / Đã thuộc* + nhịp lật sư phạm + *Hoàn tác*), thêm Widget #5 `WordSpotlightWidgetProvider` (`2×2` & `4×1`), gợi từ trên `QuickBarWidgetProvider`, đồng bộ bảng màu Apple HIG Dark. | `android/app/src/main/kotlin/com/in4up/widgets/*.kt`, `android/app/src/main/res/{layout,drawable,xml,values*}/*`, `AndroidManifest.xml` | Biên dịch APK Android arm64 thực tế trên CI + kiểm tra ràng buộc `RemoteViews` `minSdk 24`. |
| **P3** | **iOS `WidgetKit` & Lock Screen**: Nâng cấp `FlashcardSrsWidget.swift` + `RateFlashcardIntent` / `UndoFlashcardIntent` (iOS 17+), thêm `WordSpotlightWidget.swift` (`systemSmall` + Lock Screen `accessoryRectangular`) với lịch tự xoay 24 mốc/ngày (30 phút/lần), nối `drainSrsJournal` ở `AppDelegate.swift`. | `ios/In4UpWidgets/*.swift`, `ios/Runner/AppDelegate.swift`, `ios/Runner.xcodeproj/project.pbxproj` | Kiểm tra hợp đồng Swift iOS 15.0 deployment-safe, `AppIntents` weak-link & cấu trúc `pbxproj`. |
| **P4** | **Màn Quản lý trong App & Cổng Đa ngôn ngữ Rule #5**: Bổ sung mục ghim 1 chạm Widget *Từ Đập Vào Mắt*, công tắc *Gợi từ trên thanh tìm kiếm*, tuỳ chọn khôi phục từ *Đã thuộc* và phủ 100% 8 ngôn ngữ. | `lib/features/home_widgets/screens/home_widgets_settings_screen.dart`, `tool/priority_native_pack.json`, `test/files/home_widgets_test.dart` | Xanh toàn bộ CI (`app_analyze`, `locale_chrome_no_vietnamese_test`, `owner_requests_test`, APK build). |

---

## 5. Câu hỏi Xác nhận Nhanh (Kèm Đề xuất Tối ưu Mặc định)

Để bắt tay vào triển khai chính xác tuyệt đối theo ý bạn, mình đề xuất sẵn **5 thiết lập mặc định tối ưu** dưới đây (bạn chỉ cần nhắn **«Xác nhận»** hoặc chỉnh điểm nào muốn đổi):

- **Q1 — Bộ 3 nút đánh giá nhanh trên Widget Vườn Trí Nhớ:** Dùng đúng 3 nút trực quan **`[🔁 Chưa nhớ]` · `[⏳ Ôn sau]` · `[✓ Đã thuộc]`** (kèm nút nhỏ `↩ Hoàn tác` trên thanh tiêu đề, và chạm thân thẻ để lật nghĩa). Khi thẻ đang úp mà bấm *Chưa nhớ*, widget **lật hiện nghĩa ngay tại chỗ trước** rồi mới chuyển thẻ để người học kịp nạp đáp án. *(Đề xuất: Đồng ý).*
- **Q2 — Ngữ nghĩa của nút `[✓ Đã thuộc]` («Xong không ôn»):** Ẩn từ đó khỏi hàng đợi nhắc ôn tự động và khỏi vòng xoay Widget để không làm phiền nữa (`widgetRetiredAt` trên Kho từ + `markRetired` +90 ngày bên Vườn nhớ), nhưng **không xoá từ** và luôn có nút bật ôn lại trong Kho từ vựng; đồng thời giữ nguyên độc lập điểm kỹ năng *Nghe* theo Quy tắc vàng #2. *(Đề xuất: Đồng ý).*
- **Q3 — Bề mặt «Từ Đập Vào Mắt» (`Word Spotlight`):** Triển khai đồng thời **(a) Widget riêng «Từ Đập Vào Mắt» (`2×2` & `4×1` + Lock Screen iOS)** hiển thị chữ lớn *Từ + Nghĩa lộ sẵn* tự đổi mỗi 30 phút, **VÀ (b) Gợi từ luân phiên ngay trên ô tìm kiếm của Widget Thanh Lệnh Nhanh `4×1`** (có công tắc tắt/bật trong Cài đặt). *(Đề xuất: Làm cả hai để tối đa tần suất gặp từ).*
- **Q4 — Chiến lược chọn từ «Đập vào mắt»:** Ưu tiên tự động theo tỷ lệ **45% từ hay quên / điểm mù + 30% từ mới lưu trong 48h qua + 25% từ sắp đến hạn** (thay vì bốc ngẫu nhiên cả từ dễ). *(Đề xuất: Đồng ý).*
- **Q5 — Phạm vi nền tảng:** Triển khai trọn gói cả **Android + iOS `WidgetKit`** theo chuẩn màu **Apple HIG Dark (`#090D16` / `#121826`)** và giữ nhánh sạch để PR tuyến tính về `251e`. *(Đề xuất: Đồng ý).*
