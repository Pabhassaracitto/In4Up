# ADR-0069 — I4U Design 2: Tái quy hoạch Tab Hiểu & Tab Nhớ chuẩn Apple HIG Calm Bento

- **Trạng thái**: Chấp thuận (`Accepted`)
- **Ngày**: 2026-12-02
- **Tham chiếu**: `docs/plans/PLAN-063-apple-hig-understand-remember-design2.md`, ADR-0001, ADR-0015, ADR-0027 (`PSRC-197`), ADR-0055 (`PLAN-057`), ADR-0064 (`PLAN-059`)

---

## Bối cảnh

Sau đợt quy hoạch *Design 1* (`ADR-0055`, `ADR-0062`, `ADR-0064`), hai không gian tiếp nhận là **Tab Đọc** và **Tab Nghe** đã đạt chuẩn *Apple Books / Apple Podcasts Studio* (thanh công cụ 5 điểm chạm tĩnh `≥44pt`, khử chồng tầng chrome, nền kính ngọc bích thống nhất). Ngược lại, hai không gian xử lý nhận thức sâu là **Tab Hiểu** (`lib/screens/understand_mode/`) và **Tab Nhớ** (`lib/screens/memory_mode/`) vẫn còn nhiều bất cập kiến trúc và tương tác:

1. **Tab Hiểu**:
   - Đang chồng `ShellMiniPlayer` ngay bên dưới thanh điều khiển phát nội bộ (`_shouldShowShellMiniPlayer` chỉ tắt ở Tab Nghe), đồng thời lặp lại tiêu đề bài nghe trên AppBar và giữ cố định 2 viên `StatusPill` dù cả Audio lẫn Text đã sẵn sàng.
   - Bẫy tương tác cụt: Cả màn hình chờ của tab *Shadowing* lẫn sheet *Cách set A–B Loop* đều hướng dẫn *"Long press vào câu trong tab Đồng bộ hoặc dùng nút A–B"*, nhưng `KaraokeTranscriptView` không truyền `onLineLongPress` và thanh đáy cuộn ngang không có thao tác đặt mốc `A → B`.
   - Ngõ cụt `.txt / .md / .docx`: Khi mở tệp văn bản thuần kèm âm thanh, `hasText` chuyển sang `true` làm ẩn nút `GenerateLrcButton` ở màn hình chờ, nhưng vào tới `_buildSyncTab` lại chắn bằng thông báo tĩnh bắt quay về Tab Nghe.

2. **Tab Nhớ**:
   - Chồng 6 tầng thanh công cụ dọc trước khi hiển thị thẻ đầu tiên (gồm tới 3 điểm kêu gọi ôn tập trùng lặp).
   - Bẫy tâm lý HCI trên nút loa từng thẻ (`_MemoryVocabSpeaker`): Gắn công tắc trạng thái toàn cục (`toggleFor` bật/tắt `autoRead`) vào vị trí thị giác của nút phát cục bộ trên từng thẻ — khiến bấm loa ở thẻ thứ hai lại tắt âm toàn bộ khu vườn thay vì đọc từ đó.
   - 3 Bottom Sheet đầy đủ chức năng (`WordDetailSheet`, `ReviewSettingsSheet`, `MemoryStatsSheet`) bị đứt dây gọi trên UI sau khi bỏ `MemoryBottomBar`, khiến người học chạm thẻ chỉ thấy rung câm và mất lối vào công tắc `ADR-0027` (*Chấm điểm khi chưa lật thẻ*).
   - Thuật toán chia hàng lưới vườn chạy `O(N²)` và lấy `perRow` của thẻ đầu hàng áp cho cả hàng — làm vỡ nát thẻ `Hạt giống` (vốn rộng 1 cột) thành ô hẹp 1/4 màn hình khi sắp xếp theo *A–Z / Khẩn cấp / Mới nhất*.
   - Cỡ chữ động ở giai đoạn `bloom` rơi xuống `10.2sp` (`< 11sp`) với `textOpacity = 0.45` (độ tương phản ~1.7:1, thấp hơn chuẩn WCAG AA 4.5:1), nền sheet còn hardcode `0xFF0D0D1A`, và vuốt xóa trong danh sách không có *Hoàn tác (`Undo`)*.

---

## Quyết định

### D1 — Định vị nhận thức rõ rệt cho cặp Hiểu – Nhớ
- **Tab Hiểu (*Comprehension Studio*)**: Chuyên trách giải mã câu, lặp đoạn A–B chính xác đến từng câu và luyện nhại kiểm chứng độ hiểu; dùng thanh đáy **5 Điểm Chạm Tĩnh (`≥44×44pt`)** đồng nhất triết lý `ADR-0055` (`Tua lùi 10s · Phát/Tạm dừng · Tua tới 10s · Lặp A–B · Tốc độ`), tự ẩn `ShellMiniPlayer` và tiêu đề bài nghe lặp trên AppBar.
- **Tab Nhớ (*Unified Memory Sanctuary*)**: Giữ bất biến **Quy tắc vàng #2** và **ADR-0015 §3** — không tạo thuật toán lịch ôn mới, không gộp 3 kỹ năng SM-2 (*Hiểu · Nghe · Đọc*). Lộ trình P0 làm sạch toàn bộ tương tác/thị giác; P1 hợp nhất cầu dữ liệu `VocabularyProvider ⇄ MemoryController` về một con số `dueCount` duy nhất và đưa 3 đơn vị ghi nhớ (*Từ & Khái niệm · Thuộc lòng · Âm mục*) lên Segmented Bar.

### D2 — Tách bạch *Global Mode Toggle* và *Item Action* cho Âm thanh Từ vựng
- Nút loa trên từng thẻ vườn (`MemoryCardWidget`), từng dòng danh sách (`MemoryListView`) và trong `WordDetailSheet` luôn là **hành động cục bộ**: chạm là phát ngay từ vựng của đúng mục đó (`MemoryVocabAudio.instance.speakOnce`), vùng chạm đạt chuẩn `44×44pt`, không bao giờ tắt công tắc toàn cục khi người học chạm sang từ thứ hai.
- Công tắc **Tự đọc (`autoRead`)** được đưa về đúng vị trí của một trạng thái toàn cục trên `MemoryTopBar` và `FlashcardPresenter` (`MemoryVocabAudio.instance.toggleAutoRead`), hoạt động xuyên suốt cả chế độ Vườn lẫn Danh sách. Khi bật chế độ *Hiện nghĩa trước* (`showMeaningFirst`), chỉ tự đọc từ khi thẻ đã lật để không lộ đáp án.
- Giữ nguyên phương thức `MemoryVocabAudio.toggleFor` để bảo toàn 100% hợp đồng bất đồng bộ và kiểm thử chống race condition hiện hành.

### D3 — Khôi phục 3 Sheet chi tiết/cài đặt/thống kê & An toàn thao tác xóa (`Undo`)
- Chạm vào thẻ trong `MemoryGardenView` hoặc dòng trong `MemoryListView` mở `WordDetailSheet` (xem nghĩa, phiên âm, ví dụ, ngữ cảnh gốc, hành trình trí nhớ, nghe phát âm, sửa nhanh và xóa an toàn). Nhấn giữ thẻ trong Vườn giữ nguyên sheet chấm nhanh 4 mức (`GardenRating` — bảo toàn hợp đồng `PSRC-22`).
- Trên `MemoryTopBar` và `FlashcardPresenter`, nối lại nút mở `ReviewSettingsSheet` (`Key('memory-top-review-settings')` / `Key('memory-review-settings')`) và `MemoryStatsSheet` (`Key('memory-top-stats')`), khôi phục toàn diện quyền điều khiển `allowRateBeforeFlip` (`ADR-0027`), `showMeaningFirst`, `maxCards`, `shuffle`.
- Mọi thao tác vuốt xóa trên `MemoryListView` phải đi kèm `SnackBar` có nút **Hoàn tác (`Undo`)** khôi phục nguyên vẹn `MemoryItem` (gồm lịch ôn và vị trí cũ) qua `MemoryController.restoreItem`.

### D4 — Lưới Vườn `O(N)` Bất biến theo Kiểu Sắp xếp & Chuẩn Tiếp cận Apple HIG / WCAG AA
- Thay vòng lặp tính chỉ mục hàng `O(N²)` bằng hàm thuần phân hàng một lượt `O(N)` (`buildAdaptiveGardenRows`): sức chứa cột tối đa của một hàng luôn bằng `min` sức chứa của **mọi thẻ trong hàng đó** (`seed: 1`, `sprout/tree: 2`, `branch/bud: 3`, `bloom: 4`). Nhờ vậy thẻ `Hạt giống` luôn đứng trọn chiều ngang dù danh sách đang sắp xếp theo bất kỳ tiêu chí nào.
- Bỏ banner `_DueIndicator` trùng lặp lần thứ 3 ngay dưới `MemoryTopBar` để trả lại `44pt` chiều dọc cho khu vườn.
- Chặn sàn cỡ chữ động `MemoryItem.getFontSize` `≥ 12.0sp` (phụ đề nghĩa `≥ 11.0sp`), nâng `textOpacity` tối thiểu lên `0.88` kết hợp sắc độ sáng trên nền tối để đạt độ tương phản WCAG AA `≥ 4.5:1` ở mọi giai đoạn; thay toàn bộ màu nền hardcode `0xFF0D0D1A` bằng token `AppColors.surfaceModal` / `AppColors.bgBase`.

### D5 — Khép kín Luồng Tương tác Lặp Câu & Văn bản chưa có LRC ở Tab Hiểu
- Nối `onLineLongPress` trên `KaraokeTranscriptView` ở Tab Hiểu để đặt vòng lặp A–B trực tiếp từ mốc thời gian câu được nhấn giữ tới đầu câu kế tiếp; đồng thời nút `A–B` trên thanh đáy hỗ trợ chu trình 1 chạm *Đặt A → Đặt B → Tinh chỉnh Loop* (nhấn giữ để xóa Loop đang chạy hoặc xem hướng dẫn).
- Khi đã có âm thanh và văn bản (`textProvider.hasLyrics`) nhưng chưa có dòng LRC định thời gian (`understand.lrcLines.isEmpty`), hiển thị thẻ hành động Calm Bento ngay tại chỗ kèm `GenerateLrcButton` và `LrcEditorPanel` thu gọn — chấm dứt ngõ cụt bắt người dùng quay sang Tab Nghe.

### D6 — Chuẩn hóa Việt ngữ & Đa ngôn ngữ 8 Locale (Quy tắc vàng #5)
- Giữ nguyên tên định danh enum `MemoryStage` khi lưu JSON (`seed, sprout, tree, branch, bud, bloom`) để tương thích ngược tuyệt đối với dữ liệu người dùng, đồng thời chuẩn hóa nhãn hiển thị tự nhiên, tích cực (`"Hạt giống"`, `"Ôn nhanh"`, `"Nhấn giữ câu muốn lặp"`, `"Lặp A–B"`).
- Mọi chuỗi giao diện mới khai báo đầy đủ 8 ngôn ngữ ưu tiên (`en, hi, zh, zh_TW, si, my, th, ja`) trong `tool/priority_native_pack.json` và đồng bộ qua `tool/generate_priority_native_pack.py`.

---

## Hệ quả

- **Tích cực**: Xóa bỏ hoàn toàn các điểm chạm "rung câm", vòng lặp hướng dẫn cụt, lỗi tắt loa ngoài ý muốn và hiện tượng chồng 2 thanh phát nhạc; tăng diện tích hiển thị nội dung thực thêm `44–106pt`; tốc độ cuộn Vườn Nhớ đạt `O(N)` mượt mà với kho từ lớn; độ tương phản và vùng chạm tuân thủ nghiêm ngặt hợp đồng Apple HIG của dự án.
- **Tương thích**: Giữ nguyên 100% schema JSON lưu trữ, các `Provider` cốt lõi, các khóa `Key` và toàn bộ cổng kiểm thử tự động hiện hành.
