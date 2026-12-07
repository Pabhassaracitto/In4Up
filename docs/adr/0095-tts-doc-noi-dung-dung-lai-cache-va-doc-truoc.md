# ADR-0095 — TTS đọc NỘI DUNG, «Tạo bản đọc» dùng lại cache, đọc trước cho engine trên máy

- Trạng thái: Accepted — 2026-12-03
- Card: TTS-CLEAN-001 · TTS-RENDER-REUSE-001 · TTS-SPEED-001 · TTS-PREFETCH-001
- Liên quan: ADR-0083 («Tạo bản đọc» bản đầu), ADR-0091 (bản đọc mọi engine),
  PSRC-187 (đọc theo đoạn), TTS-VOICE-CACHE-001 (khoá cache theo danh tính)

## Bối cảnh

Owner thử VieNeu trên Galaxy S9 FE: RTF 1,3–1,4 (tạo chậm hơn phát) — đọc
trực tiếp lần đầu bị ngắt giữa đoạn, lần sau (đã có cache) mượt. Hai câu hỏi:

1. Đã nghe xong cả bài (cache đầy đủ) mà bấm «Tạo bản đọc» vẫn tổng hợp lại
   từ đầu — có nên dùng lại cache không?
2. Cần bộ lọc thông minh: không đọc `**`, `-`, `#`…; PDF/web phải đọc nội
   dung, không đọc số trang.

Đọc code (xác minh, không suy đoán):

- **«Tạo bản đọc» gần như không bao giờ trúng cache** vì ba lý do:
  (a) tab Đọc `speak` TỪNG DÒNG (mỗi dòng cắt bằng `chunkTextForTts`), còn
  bản đọc nối cả bài rồi cắt 200 ký tự XUYÊN dòng ⇒ chữ của đoạn khác nhau ⇒
  khoá khác nhau; (b) bản đọc chỉ `get`, không bao giờ `put`; (c) khoá có tốc
  độ/cao độ, mà VieNeu bỏ qua cả hai (audio.cpp `vieneu_v3_turbo` không đọc
  `speaking_rate`/`pitch_shift`) ⇒ đổi tốc độ là mất cache vô ích.
- **Không có bộ lọc ký hiệu nào** trước TTS.
- **Piper bị áp tốc độ hai lần**: tổng hợp ở `_speed` rồi `_playFile` lại
  `setSpeed(_speed)` ⇒ chọn 1,5× nghe như ~2,25×.
- **Sai đơn vị cao độ VieNeu**: truyền hệ số (1,0) vào tham số tính bằng
  bán cung (0 = giữ nguyên).
- Đọc trước (`_prefetchOnline`) chỉ cho engine online; engine trên máy chỉ
  chuẩn bị TRƯỚC MỘT đoạn kế trong cùng một dòng.

## Quyết định

### 1. TTS-CLEAN-001 — đọc nội dung, không đọc ký hiệu

`lib/features/tts/tts_speech_text.dart` (thuần Dart, không phụ thuộc engine):

- `cleanSpeechLine`: bỏ tiêu đề `#`, trích dẫn `>`, gạch đầu dòng/ô việc
  (chỉ khi có khoảng trắng theo sau — `-5` giữ nguyên), ảnh/link markdown
  (giữ chữ của link), URL, thẻ HTML, chú thích `[1]`, `[2-4]`, `[^a]`, số mũ
  chú thích, dòng dẫn mục lục `.....12`, ô điền `_____`, đậm/nghiêng/gạch/code
  (nghiêng chỉ khi không dính chữ/số — `2*3`, `snake_case` giữ nguyên), mũi
  tên → dấu phẩy, emoji, bảng `|a|b|` → «a, b»; dòng không còn chữ/số ⇒ `''`.
- `isPageMarkerLine`: `12`, `- 12 -`, `— 3 —`, `Trang 12`, `Page 3 of 10`,
  `12/300`, `p. 4`. Chỉ bỏ khi BIẾT đó là một dòng của tài liệu (văn bản nhiều
  dòng, tab Đọc, «Tạo bản đọc») — một mình «12» có thể là câu trả lời thật.
- KHÔNG đổi số/ngày/viết tắt thành chữ (việc của engine/G2P).
- Áp dụng ở `TtsService.speak` và `synthesizeToFile` (mọi nơi đọc), trước nhận
  diện ngôn ngữ, chia đoạn và tra cache. Tab Đọc (`FlutterTtsServiceImpl`) bỏ
  dòng số trang.
- Cài đặt › Giọng đọc: công tắc **«Đọc nguyên văn»** (mặc định TẮT =
  làm sạch), lưu `tts_clean_speech_text`.

### 2. TTS-RENDER-REUSE-001 — «Tạo bản đọc» dùng lại và bồi cache

- Chia đoạn bằng `speechChunksByLine` = đúng cách tab Đọc: theo dòng, làm
  sạch, rồi `chunkTextForTts` với cùng `chunkChars` của engine ⇒ đoạn đã nghe
  trùng chữ, trùng khoá.
- Đoạn mới tạo được `put` NGƯỢC vào `TtsCache` (tối đa 25 % dung lượng cache
  mỗi lần — bài học/chương vào trọn, sách dài không đẩy hết bài khác ra).
- `renderJobKey` lên `v2` (+ cờ làm sạch): `chunk_NNNN.wav` của job `v1` đánh
  số theo cách cắt cũ nên không được dùng lại.
- Màn «Tạo bản đọc» báo trước «Đã có sẵn X/Y đoạn» (`inspectReuse` — chỉ đọc
  đĩa, không nạp model) và ước lượng thời gian theo PHẦN CÒN LẠI.

### 3. TTS-SPEED-001 — engine trên máy tạo ở 1,0×, player áp tốc độ

- VieNeu và Piper luôn tổng hợp với `kLocalTtsCacheSpeed`/`kLocalTtsCachePitch`
  (= 1,0), khoá cache dùng đúng hai hằng này ⇒ đổi tốc độ không mất cache;
  bản ghi 1,0× cũ vẫn hợp lệ. Tốc độ do player áp (giữ cao độ). Hết lỗi Piper
  nhân đôi tốc độ.
- VieNeu: `pitch` tính bằng bán cung, mặc định 0,0.
- `TtsCache`: 100 → 256 MB, loại bỏ theo LRU thật (cache hit cập nhật mtime).

### 4. TTS-PREFETCH-001 — đọc trước cho engine trên máy

- `TtsService.prefetchUpcoming(List<TtsUpcomingUtterance>)`: tạo trước vào
  cache các câu sắp đọc, chỉ khi VieNeu/Piper là engine đầu tiên dùng được cho
  câu đó (cùng route, cùng giọng, cùng khoá với `speak`).
- Một cổng tuần tự (`_PrioritySynthGate`): mỗi lúc một lần tổng hợp, lượt của
  câu ĐANG đọc luôn đi trước; đoạn đang được tạo thì chờ chính lần đó
  (`_localInFlight`), không tạo trùng. Đọc trước chỉ chạy sau khi câu hiện tại
  đã có tiếng; `stop()` huỷ hàng đợi.
- Tab Đọc: `PlaybackEngine` báo 3 câu kế (bản dịch của dòng hiện tại + các
  dòng sau, theo chế độ song ngữ) qua giao diện tuỳ chọn
  `TtsUpcomingPrefetcher`; bản giả trong test không cần cài đặt.

## Hệ quả

- Nghe trực tiếp một bài rồi «Tạo bản đọc» ⇒ chỉ còn ghép + nén. Tạo bản đọc
  trước rồi mở tab Đọc ⇒ phát ngay từ cache (trong hạn mức ghi ngược).
- Với RTF ≈ 1,3–1,4, đọc trước 3 câu bù được phần lớn khoảng hở giữa các dòng
  khi người dùng nghe liền mạch; câu đầu tiên vẫn phải chờ tạo. Khuyến nghị
  giữ nguyên: đọc trực tiếp dùng Piper/Edge, VieNeu là «studio» tạo trước.
- Bản đọc tạo trước PR này (job `v1`) không được chạy tiếp — tạo lại một lần
  (đoạn đã nghe ở tab Đọc vẫn được dùng).
- Tổng hợp lại một đoạn VieNeu cho ra bản đọc khác (seed ngẫu nhiên trong
  audio.cpp) — cache cũng giữ cho giọng nhất quán giữa các lần nghe.
- Chưa kiểm trên máy: giữ cao độ khi đổi tốc độ trên Windows
  (`just_audio_windows` → WinRT `PlaybackRate`) và Android (Sonic).
