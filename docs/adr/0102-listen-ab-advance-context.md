# ADR-0102 — Lặp A–B tiếp theo theo ngữ cảnh câu / khoảng (THƯ-39)

- Trạng thái: Accepted (Owner duyệt quy ước trong THƯ-39, 2026-12-24)
- Mã việc: `LISTEN-AB-CONTEXT-001`
- Thay thế một phần: cổng "A/B trùng mốc dòng trong 50 ms" của PSRC-275 trong
  `lib/models/loop_advance.dart` + nhãn `nextRepeatLabelFor` ở `LoopPresets`.
  Phần còn lại của PSRC-275 (giữ đúng độ dài B−A khi theo khoảng, câu cuối
  không bịa đoạn) giữ nguyên.

## Bối cảnh

Owner phản ánh: file đã có lời nhưng nút lặp tiếp vẫn chuyển theo khoảng.
Rà production cho thấy nguyên nhân xác định được: nhánh theo câu chỉ chạy khi
`loopRegionAlignsWithLines` đúng, tức A hoặc B trùng mốc bắt đầu của một dòng
trong sai số 50 ms. Người dùng đặt A–B nằm trọn trong một câu (ví dụ mốc
10 s/20 s, vùng 12–18 s) — trường hợp thường gặp nhất — rơi thẳng về khoảng.
Bằng chứng mô phỏng đúng thuật toán cũ: 12–18 ⇒ 18–24 thay vì câu kế 20–30;
vùng trong lòng câu cuối 42–48 ⇒ 48–54 lặng lẽ, không báo câu cuối.

## Quyết định

1. **Mặc định Tự động theo ngữ cảnh.** Với mốc câu hợp lệ của bài đang phát,
   xác định câu chứa mốc A (kể cả A nằm giữa câu) rồi lấy câu ngay sau làm
   vùng mới; đầu vùng = mốc câu kế, cuối vùng = mốc câu sau nữa (câu kế là
   câu cuối thì bắt đầu + độ dài A–B). Neo theo A giữ nguyên ngữ nghĩa đã
   nghiệm thu từ PSRC-275 cho ca đúng biên và vùng dài hơn một câu (trượt
   đúng một câu). Không đòi A/B trùng biên; sai số 50 ms chỉ còn dùng khi xác
   định A thuộc câu nào.
2. **Không mốc hợp lệ ⇒ theo khoảng + báo rõ.** A mới = B cũ, B mới = A mới +
   độ dài cũ. Trần 10 phút cũ của nhánh khoảng bị bỏ (Owner chốt giữ nguyên
   độ dài; constant giữ lại đánh dấu deprecated để không vỡ biên dịch cũ).
   Vẫn kẹp theo thời lượng file: không vượt thời lượng, không tạo đoạn 0,
   sát cuối file chấp nhận ngắn hơn tối thiểu 400 ms thay vì nới vượt file.
3. **Câu cuối đã nhận diện ⇒ giữ vùng, báo câu cuối** ở mọi chế độ muốn theo
   câu; tuyệt đối không lặng lẽ đổi sang khoảng.
4. **Ba lựa chọn Tự động / Theo câu / Theo khoảng** trong một phiên nghe,
   giữ ở `PlayerLoopMixin` (bộ nhớ, không lưu qua khởi động lại — chưa có
   thỏa thuận lưu vĩnh viễn). Chọn Theo câu mà thiếu mốc hợp lệ ⇒ vùng giữ
   nguyên, nút vô hiệu hóa kèm dòng trạng thái giải thích; không giả vờ.
5. **Nhãn = hành vi.** UI xem trước bằng chính phép tính sẽ chạy khi bấm
   (`previewNextLoopRegion` / `LoopAdvanceResult.basis`); nút chỉ ghi
   "Lặp câu tiếp" khi `basis == sentence`.
6. **Mốc được làm sạch trước khi tính** (`sanitizeLoopLineStarts`): bỏ mốc âm
   và từ thời lượng trở đi, sort, bỏ trùng nguyên văn. Thuần biến đổi — không
   sửa dữ liệu gốc, không tạo timestamp giả từ văn bản chưa đồng bộ.
7. **Lời xuất hiện giữa phiên** (STT/LRC nạp khi đang lặp): báo ngắn một lần,
   áp dụng từ lần bấm tiếp; không seek, không đổi vùng đang lặp. Đổi bài luôn
   clear `UnderstandProvider` ở player nên mốc bài cũ không nhiễm bài mới;
   đường bấm chỉ đọc mốc hiện hành tại thời điểm bấm.

## Hệ quả

- Mở rộng `LoopAdvanceResult` (thêm `basis`, `mode`,
  `hasValidSentenceMarkers`); `usedLyrics`/`reachedEnd` giữ tương thích.
- Đường bấm production chuyển vào `PlayerLoopMixin.advanceLoopToNext` để
  test engine/UI thật thay vì chỉ test hàm thuần.
- Lặp bài/danh sách (THƯ-18), số lần lặp, khoảng lặng, queue, phát nền:
  không đổi hợp đồng.
- JSON pack ưu tiên + English overrides thêm 9 chuỗi mới (8 locale), sinh lại
  `generated_priority_native_pack.dart` bằng generator của dự án.

## Kiểm chứng

- Test fail-trước/pass-sau qua UI production (`test/listen_ab_advance_widget_test.dart`
  đăng ký vào host có trong ma trận CI) và engine thật (nhóm đăng ký trong
  `test/listen_ab_advance_test.dart`): trong câu, đúng/lệch biên, không lời,
  câu cuối/cận cuối, mốc trùng/lệch thứ tự/âm/chồng/ngoài thời lượng, đổi bài
  và thêm lời giữa phiên, ba chế độ.
- Chưa kiểm trên máy Android thật (sandbox không có thiết bị): ghi rõ trong PR.
