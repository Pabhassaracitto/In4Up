# PLAN-057 — Quy hoạch Kiến trúc Nút Chức năng Tab Đọc & Tab Nghe (Apple HIG 5-Slot Studio)

- **Trạng thái**: Đang triển khai (`doing`)
- **Ngày**: 2026-11-24
- **ADR liên quan**: `docs/adr/0055-apple-hig-read-listen-5-slot-controls.md`

---

## 1. Bối cảnh & Chẩn đoán

1. **Tab Đọc (`ReadBottomDock`)**:
   - Trước đây hàng dock đáy đặt 9 phần tử (`Đọc`, `A−`, `A+`, `Dịch`, `IPA`, `Đánh dấu`, `Từ đã lưu`, `Tùy biến`, `Mũi tên`) khiến vùng giữa cuộn ngang ngầm, ô chạm nhỏ (~33pt) và `A−`/`A+` chiếm vĩnh viễn 2 vị trí dù người dùng chỉ chỉnh cỡ chữ thỉnh thoảng.
   - Nút `Đọc` không hiển thị rõ phạm vi hiện hành (*Dòng* hay *Cả bài*) trên mặt nút.

2. **Tab Nghe (`ListenModeScreen` + `MainShell`)**:
   - Khi đang phát âm thanh, phần trên chồng 4 tầng chrome (AppBar in tên bài lần 1, Mode bar, thanh Nguồn 48pt, `_SongInfoBar` in tên bài lần 2 + huy hiệu tốc độ lần 2).
   - Hàng `_SmartActionBar` gồm 8 chip cuộn ngang với 8 màu sặc sỡ ngay cả khi đang tắt (Rainbow Toolbar), làm mất tín hiệu thị giác đâu là chế độ thực sự đang bật.
   - Sheet `Thêm` (`_AdvancedSheet`) chép lại nguyên xi `AB Loop`, `Tốc độ` và `AI Tạo lời` đã có ngoài thanh chính.

---

## 2. Kiến trúc Giải pháp Chuẩn Apple HIG («The Rule of 5 Primary Controls»)

### Pha 1 — `READ-HIG-5SLOT`: Apple Books Studio Dock (Tab Đọc)
1. **5 vị trí cố định trên mặt tiền `ReadBottomDock` — Không cuộn ngang, ô chạm ≥ 44pt**:
   - **Slot 1 — `[ ▶ Đọc · Dòng / Bài ]`** (`Key('read-bottom-dock-play')` + nút phụ mở ngăn Đọc `Key('read-bottom-dock-expand')` gộp chung tinh tế): Hiện rõ phạm vi đang chọn; chạm phát/dừng ngay, chạm mũi tên cạnh nút (hoặc giữ) bung ngăn *Âm thanh & Giọng đọc*.
   - **Slot 2 — `[ Dịch ]`**: Bật/tắt bản dịch song ngữ 1 chạm; nhấn giữ bật/tắt làm mờ bản dịch (*Luyện nghe*).
   - **Slot 3 — `[ IPA ]`**: Bật/xoay vòng lớp phiên âm IPA 1 chạm.
   - **Slot 4 — `[ Aa ]`** (`Key('read-bottom-dock-display')`, tooltip `'Tùy biến'`): Chuẩn Apple Books — mở ngay ngăn *Tùy biến* với thanh chỉnh cỡ chữ trực quan `A− [ 18pt ] A+`, chip *Bố cục đọc*, chế độ màu từ vựng, *Box từng từ* và *Focus*.
   - **Slot 5 — `[ ••• ]`** (`Key('read-bottom-dock-tools')`, kèm huy hiệu số đoạn đánh dấu nếu có): Mở ngay ngăn *Công cụ đọc* với hàng lối tắt nhanh *Đánh dấu đoạn (`Mark`)*, *Từ đã lưu (Split-view)*, *Tách dòng tự động*, *Về thư viện đọc* và 4 thao tác câu.
2. **Bảo toàn tuyệt đối hợp đồng GPU & Test**:
   - Không dùng `AnimatedSize`, `AnimatedSlide`, `AnimatedOpacity`, `ClipRect` trên `ReadBottomDock`.

### Pha 2 — `LISTEN-HIG-5SLOT`: Apple Podcasts Pro Studio (Tab Nghe)
1. **Dọn chồng tầng Header khi đang phát nhạc**:
   - Ẩn thanh `Nguồn` của Shell khi trình phát Nghe đang mở bài (`currentSongPath != null`) — người học đổi bài/nguồn qua tiêu đề bài hát (`QuickAudioSheet`) hoặc nút Thư viện trên AppBar.
   - Không lặp lại tên bài lần 2 trên AppBar khi đang đứng ngay tại trình phát Tab Nghe; bỏ huy hiệu tốc độ trùng trên `_SongInfoBar`; dời nút `Voice commands` vào ngăn tiện ích `•••` để trả sạch mặt sóng âm `Waveform`.
2. **5 Nút Tĩnh Chuẩn Mực dưới cụm Transport — Đơn sắc khi nghỉ, Sáng màu khi kích hoạt**:
   - **Slot 1 — `[ 1.0× ]` (Tốc độ)**: Hiện đúng tốc độ thực, bung inline panel chọn tốc độ.
   - **Slot 2 — `[ A–B / Lặp ]` (Vòng lặp thông minh)**: Chạm đặt A → đặt B → mở bảng tinh chỉnh A–B, số vòng lặp & khoảng lặng nhại lại; nhấn giữ mở nhanh lặp cả bài.
   - **Slot 3 — `[ Tạo lời / Lời thoại ]` (Phụ đề thông minh theo ngữ cảnh)**:
     - Chưa có lời: hiện `Tạo lời` → mở bảng AI Whisper/Sherpa.
     - Đang tạo lời: hiện phần trăm tiến độ trực tiếp.
     - Đã có lời: hiện `Lời thoại` (sáng màu khi rèm Karaoke đang mở, tắt màu khi rèm đóng) → chạm 1 lần bật/ẩn rèm tức thì; nhấn giữ (hoặc bấm nút ✨ trên tiêu đề rèm) mở bảng AI / Trình sửa LRC. Giữ chip mảnh gọn khi rèm ẩn để kéo lên dễ dàng trên màn hình thấp.
   - **Slot 4 — `[ Âm mục ]` (Mốc nghe & Mục lục)**: Chạm mở Âm mục (`Soundlist`), nhấn giữ cắm mốc tức thì tại giây đang nghe (`+ Dấu`).
   - **Slot 5 — `[ ••• ]` (Tiện ích Phòng Nghe — Không trùng lặp)**: Gom *Cắm dấu nhanh tại mốc hiện tại*, *Hẹn giờ ngủ (`💤`)*, *Lặp cả bài*, *Tự tạo mục lục AI*, *Tạo lời / Sửa LRC*, *Điều khiển giọng nói* và *Dữ liệu âm thanh*.
