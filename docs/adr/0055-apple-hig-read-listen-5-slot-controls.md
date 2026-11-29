# ADR-0055 — Quy hoạch 5 Cụm Nút Chức năng Tĩnh chuẩn Apple HIG cho Tab Đọc & Tab Nghe

- **Trạng thái**: Chấp thuận (`Accepted`)
- **Ngày**: 2026-11-24
- **Tham chiếu**: `docs/plans/PLAN-057-apple-hig-read-listen-controls.md`, ADR-0021 (`READ-UI-120`), ADR-0024 (`READ-UI-121`), ADR-0054 (`PLAN-056`)

---

## Bối cảnh

Sau các đợt bổ sung tính năng độc lập, cả hai màn hình học chính là **Tab Đọc** (`ReadBottomDock`) và **Tab Nghe** (`ListenModeScreen`) đều rơi vào hiện tượng thanh công cụ cuộn ngang nhiều nút (8–9 nút), ô chạm hẹp dưới chuẩn `44×44pt`, màu sắc nút nghỉ cạnh tranh thị giác với trạng thái đang bật, và trùng lặp công cụ giữa thanh ngoài với bảng mở rộng.

## Quyết định

1. **Quy tắc «5 Điểm Chạm Vàng» (`5-Slot Non-Scrolling Ergonomic Bar`)**:
   - Thanh công cụ chính ở đáy của cả Tab Đọc và Tab Nghe dùng bố cục `Row` cố định (không cuộn ngang), tối đa 5 cụm chức năng với chiều cao chạm tối thiểu `44pt`.
2. **Tab Đọc — Chuẩn Apple Books (`Aa` + `•••`)**:
   - Đưa điều khiển cỡ chữ `A− / [cỡ hiện tại] / A+` vào đầu ngăn `Aa` (`ReadDockPanel.display`, mở bằng `Key('read-bottom-dock-display')`) thay vì chiếm 2 nút cố định ngoài mặt tiền.
   - Đưa *Đánh dấu đoạn (`Segments`)* và *Từ đã lưu (`Wordlist split-view`)* vào đầu ngăn `•••` (`ReadDockPanel.tools`, mở bằng `Key('read-bottom-dock-tools')`), kèm huy hiệu số lượng ngay trên icon `•••`.
   - Cụm phát bên trái kết hợp nút phát/dừng (`Key('read-bottom-dock-play')`, hiển thị rõ phạm vi *Dòng* hay *Bài*) với nút bung ngăn âm thanh/thu gọn (`Key('read-bottom-dock-expand')`).
   - Giữ nguyên bất biến kỹ thuật cấm `AnimatedSize` / `AnimatedSlide` / `AnimatedOpacity` / `ClipRect` trên `ReadBottomDock`.
3. **Tab Nghe — Chuẩn Apple Podcasts Studio (Monochrome Idle, Semantic Active)**:
   - Khi đang phát bài ở chế độ Nghe (`_listenModeIndex == 0` và `currentSongPath != null`), ẩn thanh `Nguồn` của `MainShell` và bỏ tiêu đề bài hát lặp lần 2 trên AppBar để nhường chiều dọc cho Sóng âm và Karaoke LRC.
   - Thay 8 chip cầu vồng cuộn ngang bằng 5 nút tĩnh: `Tốc độ`, `A–B / Lặp`, `Tạo lời / Lời thoại`, `Âm mục`, `••• Thêm`. Các nút ở trạng thái nghỉ dùng nền và chữ trung tính êm dịu; chỉ tô màu điểm nhấn khi tính năng đó thực sự đang hoạt động hoặc đang mở ngăn tương ứng.
   - Khử trùng lặp trong bảng `•••` (`_AdvancedSheet`): chỉ chứa các tiện ích phòng nghe chuyên biệt (*Cắm mốc nhanh*, *Hẹn giờ ngủ*, *Lặp cả bài*, *Tự chia mục lục AI*, *AI Tạo lời & Sửa LRC*, *Điều khiển giọng nói*).

## Hệ quả

- **Tích cực**: Không còn nút bị khuất sau cuộn ngang trên màn hình nhỏ (320–390pt); thao tác ngón cái chính xác 100%; trạng thái đang bật nổi bật tức thì; sóng âm và rèm LRC rộng thoáng hơn ~60–80pt.
- **Tương thích**: Giữ nguyên toàn bộ `Provider`, phím định danh (`Key`) và các chuỗi hợp đồng kiểm thử tự động hiện có, đồng thời phủ đủ 8 ngôn ngữ ưu tiên theo Quy tắc vàng #5.
