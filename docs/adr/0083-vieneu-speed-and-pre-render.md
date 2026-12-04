# ADR-0083 — VieNeu-TTS: đo tốc độ thật + «Tạo bản đọc» (render trước)

- Trạng thái: Accepted — 2026-12-04
- Card: PSRC-VIENEU-SPEED · PSRC-VIENEU-RENDER · Liên quan: ADR-0028 (engine
  VieNeu, audio.cpp), PSRC-187 (đọc theo đoạn), ADR-0029 (thư mục xuất)

## Bối cảnh

Sau khi VieNeu-TTS đọc được trên máy thật (PR #272, #275), owner báo: **đọc
được nhưng chậm**. Phân tích:

- VieNeu v3 Turbo là mô hình **tự hồi quy**: talker sinh 12,5 khung mã/giây âm
  thanh, mỗi khung còn chạy bộ dự đoán mã, rồi bộ giải mã 48 kHz — tất cả trên
  CPU (audio.cpp chỉ có chế độ `offline`, không streaming). Piper (VITS) tạo cả
  câu trong một lượt ⇒ nhanh hơn nhiều lần. VieNeu không thể bằng Piper về tốc
  độ; chỉ hơn về chất giọng và giọng clone.
- Lỗi tự gây: engine khai `maxCharsPerRequest = 3000` ⇒ cả đoạn văn thành **một**
  lượt tổng hợp: phải chờ tạo xong toàn bộ mới có tiếng đầu tiên, và cơ chế
  "chuẩn bị sẵn đoạn kế" của PSRC-187 không có gì để làm.
- Không có số đo tốc độ trên máy người dùng ⇒ mọi tối ưu chỉ là đoán.

## Quyết định

1. **Đọc trực tiếp theo đoạn ~200 ký tự** (`kVieneuTtsChunkChars = 200`, bằng
   `text_chunk_size` mặc định của audio.cpp). Tiếng đầu tiên đến sau ~một câu;
   đoạn kế được tạo trong lúc đoạn này phát. Nếu máy tạo chậm hơn tốc độ phát
   (RTF > 1) thì vẫn có khoảng lặng giữa câu — chia đoạn không chữa được điều đó.
2. **Đo RTF thật** (thời gian tổng hợp / thời lượng âm thanh) ở
   `VieneuTtsEngine.synthesize`, giữ 20 lần gần nhất trong `VieneuSpeedStats`
   (bỏ đoạn < 1 s khi kết luận), hiện ở thẻ VieNeu trong Cài đặt kèm kết luận:
   < 0,9 trơn tru · 0,9–1,1 sát ngưỡng · > 1,1 nên render trước.
3. **«Tạo bản đọc»** — VieNeu dùng như "phòng thu": render cả văn bản thành
   file nghe rồi nghe trơn nhiều lần.
   - Chia đoạn **cùng** `chunkTextForTts(…, 200)` với đọc trực tiếp ⇒ đoạn đã
     nghe (còn trong `TtsCache`) được dùng lại.
   - Mỗi đoạn ghi `chunk_NNNN.wav` qua `.part` → rename trong thư mục job khoá
     theo (văn bản, giọng, biến thể, tốc độ, cao độ, cỡ đoạn) ⇒ bị gián đoạn thì
     bấm lại **chạy tiếp**. `TtsCache` (giới hạn 100 MB, tự xoá cũ) không dùng
     để giữ job dài.
   - Ghép tuần tự ra đĩa (không giữ cả bài trong RAM), chèn 300 ms lặng giữa
     câu, ghi mốc thời gian từng câu.
   - Mã hoá bằng FFmpegKit có sẵn: **MP3** (`libmp3lame -q:a 4`) mặc định — mở
     được ở mọi nơi; tuỳ chọn **M4A/AAC 96k**; MP3 hỏng thì thử AAC; không có
     FFmpeg thì giữ WAV và nói rõ.
   - Phụ đề theo câu: `.lrc` cùng tên (sidecar tab Nghe tự nạp ⇒ karaoke, lặp
     câu, shadowing) + `.srt` để xuất.
   - Kết quả nằm ở `Documents/vieneu_renders/`, tự vào danh sách gần đây của
     tab Nghe (như CabinListenBridge — không sao chép), chia sẻ (file nghe +
     `.srt`) hoặc lưu ra thư mục xuất (ADR-0029).
   - Lối vào: thanh công cụ tab Đọc (văn bản đang mở) và thẻ VieNeu.
4. **Android foreground service** `com.in4up.tts.VieneuRenderService` giữ tiến
   trình sống khi render lâu: thông báo tiến độ + nút Huỷ. Service không tự tổng
   hợp — engine vẫn chạy trong Flutter cùng tiến trình. Kiểu FGS:
   `mediaProcessing` (Android 15+, đúng mục đích tạo/chuyển mã media),
   `dataSync` (Android 10–14). Android 15 giới hạn 6 giờ ⇒ `onTimeout` huỷ êm,
   đoạn đã tạo được giữ. Chuỗi thông báo do Dart gửi (đã dịch) ⇒ không thêm
   string resource cho 8 locale. Không lên được foreground thì vẫn render khi
   app mở.

## Hệ quả

- Khuyến nghị cho người dùng: **đọc trực tiếp dùng Piper (ngoại tuyến) hoặc
  Edge (trực tuyến)**; VieNeu cho bản đọc render trước, hoặc đọc trực tiếp trên
  máy có RTF < 0,9.
- Số đo RTF trên máy thật quyết định bước tiếp theo (số luồng CPU — đang cố
  định 4; lượng tử hoá Q4; GPU Vulkan) — không tối ưu mù.
- Render và đọc trực tiếp dùng chung engine native ⇒ render dừng đọc trước khi
  bắt đầu; chỉ một job render tại một thời điểm.

## Kiểm chứng

- `test/tts/vieneu_speed_stats_test.dart`, `test/tts/vieneu_render_timeline_test.dart`,
  `test/tts/vieneu_render_contract_test.dart`, `test/tts/vieneu_speed_panel_test.dart`,
  `test/psrc187_tts_chunking_test.dart` (hằng số 200).
- Nghiệm thu trên máy thật: đọc vài câu bằng VieNeu ⇒ thẻ VieNeu hiện RTF; tạo
  bản đọc một bài vài trang, rời app giữa chừng (thông báo tiến độ còn), huỷ từ
  thông báo, bấm lại ⇒ chạy tiếp; file vào tab Nghe với phụ đề theo câu.
