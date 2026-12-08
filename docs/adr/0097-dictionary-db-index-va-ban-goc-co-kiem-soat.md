# ADR-0097 — Từ điển: SQLite là index, bản gốc là renderer có kiểm soát

- **Trạng thái:** accepted
- **Ngày:** 2026-11-09
- **Liên quan:** DICT-HUB-001, DICT-VIEW-001, ADR-0096

## Bối cảnh

Owner so sánh app với Eudic/MDict: tra bằng `.db` nhanh nhưng nội dung hiển thị
"dẹt", bảng nhiều cột mất layout, ảnh và âm thanh không mở tự nhiên như bản gốc.
Câu hỏi đặt ra là có nên cho người dùng chọn chạy từ điển trực tiếp từ `.mdx`
(bundle `.mdx + .mdd + .css`) thay vì `.db`, hay hỗ trợ cả hai.

## Quyết định

1. **Giữ SQLite làm nguồn tra cứu duy nhất.** `.db` không phải bản "trích xuất
   mất HTML": cột `definition` lưu nguyên markup của entry, `src`/`audio_path`
   trỏ khoá trong MDD. Vì vậy không cần thêm chế độ tra trực tiếp MDX để có nội
   dung đầy đủ; tra MDX mỗi lần sẽ cần random-access + block index riêng, chậm
   hơn và dễ hỏng khi file nguồn bị di chuyển/SAF thu hồi.
2. **Thêm lựa chọn renderer theo từng bộ** (`DictInfo.viewMode`):
   - `auto`: văn bản sạch + nút "Mở bản gốc (CSS đầy đủ)" (mặc định, an toàn);
   - `fast`: chỉ văn bản sạch + ảnh/âm thanh rời, không mở WebView;
   - `original`: nút bản gốc được đưa lên trước và làm nổi bật; văn bản sạch vẫn
     còn ngay bên dưới làm dự phòng.
   Lựa chọn lưu trong manifest (`view_mode`), manifest cũ mặc định `auto`.
3. **Bản gốc là một renderer có kiểm soát, không phải trình duyệt tự do.**
   WebView tắt JavaScript, chặn navigation/network, chỉ nhận HTML đã qua
   allowlist, CSS bundle đã sanitize, ảnh/âm thanh đã xác thực từ MDD của chính
   bộ đó. CSP: `default-src 'none'`, `img-src data:`, `media-src data:`.
4. **Bổ sung âm thanh vào bản gốc.** Trước đây WebView bản gốc chỉ có ảnh; nay
   nạp chung batch ảnh + audio (tối đa 8 MiB), render `<audio controls
   preload="none">` với data URI. Không autoplay; người dùng bấm nút native của
   WebView. Khoá chỉ nhận `.wav`/`.mp3` đã kiểm header và giới hạn 2 MiB/30 giây.
5. **Không hạ thấp các giới hạn an toàn hiện có** (4 ảnh, 4 âm thanh, 2048 ký tự
   inline style) trong ADR này. Nếu QA máy thật cho thấy bộ từ điển hợp pháp bị
   cắt, sẽ nâng theo ngân sách byte/tổng dung lượng trong một thay đổi riêng có
   đo RAM.

## Hệ quả

- Người dùng có lựa chọn rõ: nhanh bằng DB, đẹp bằng bản gốc, hoặc tự động.
- Không tăng dung lượng lưu trữ, không cần import lại bộ đã cài.
- Bản gốc vẫn là màn hình riêng (full-screen) trong bản này; đưa WebView vào
  trong sheet là bước tiếp theo nếu QA xác nhận chi phí bộ nhớ chấp nhận được.
- MDD dùng codec ngoài `.wav`/`.mp3` (ví dụ `.ogg`/`.spx`) vẫn chưa phát được;
  đây là giới hạn codec của luồng audio hiện tại, không phải lỗi hiển thị.

## Bổ sung sau QA v1.37.0 (2026-11-09)

- Bộ Lạc Việt làm spinner tra cứu quay mãi: thêm timeout theo từng bộ (6 s)
  và hạn toàn trang (12 s); một bộ lỗi được báo trong `failedSources` thay vì
  giữ spinner. Khởi động từ điển và màn quản lý cũng có hạn 10–12 s thay vì
  chờ I/O vô hạn. Đồng thời cắt entry >256k ký tự trước `DictTextCleaner` và
  >512k ký tự khi render nguồn để regex/parse HTML không làm treo UI isolate.
- Âm thanh phải nằm trong câu: `sound://` và `<audio>` được render thành nút
  ngay tại vị trí trong `dictionaryTextSpans`; chỉ khoá `audioPath` không có
  trong HTML mới còn nút ở cuối khối.
- Nút bản gốc nằm ở header từng bộ (thấy cả khi thu gọn), bộ `original` hiện
  phần nguồn trước phần nghĩa sạch — không phải cuộn xuống đáy mới bấm được.
