# ADR-0074 — Nhận dạng ngôn ngữ ML Kit như tầng hỗ trợ Auto

- Ngày: 2026-12-03.
- Trạng thái: triển khai theo yêu cầu owner, **CI xanh, chờ code review và QA thiết bị**.
- Nguồn: owner yêu cầu lưu khảo sát ML Kit và tiến hành đề xuất chốt.
- Kế hoạch: [PLAN-064](../plans/PLAN-064-mlkit-learning-pipeline.md).
- Card: `MLKIT-LANG-001`.

## Bối cảnh

I4U đã có OCR Latin, Document Scanner, dịch offline và Subject Segmentation.
`LanguageDetector` hiện dùng hệ chữ/từ khóa, chạy đồng bộ trên mọi nền tảng.
Không thay API đồng bộ đó bằng platform channel: getter/build, bộ tách câu,
logic thuần và các nền tảng desktop/web vẫn cần hoạt động không có ML Kit.
Không để classifier sửa nguồn người dùng đã chọn hoặc tự tải gói dịch/giọng.

## Quyết định

1. Thêm `google_mlkit_language_id: 0.14.0`, không nâng các ML Kit package khác.
   Đối chiếu source plugin ở `flutter-ml/google_ml_kit_flutter` commit
   `f29f844e84221aea0ecd20bc42e81c8f48aae618`: Dart >=3.8, Flutter >=3.32,
   Android bundled `com.google.mlkit:language-id:17.0.6`, iOS
   `GoogleMLKit/LanguageID ~>9.0.0` (cùng thế hệ Translate hiện tại).
   Metadata pub.dev phiên bản 0.14.0 xác nhận không có dependency Dart mới
   ngoài Flutter. SHA256 trong lock lấy từ metadata phiên bản, chưa chạy
   `pub get` local vì sandbox không có Flutter/Dart.
2. `AutoLanguageIdentifier` chạy lazy trên Android/iOS. Desktop/web trả
   heuristic cũ ngay, không gọi channel, không có bootstrap/model download API.
3. Nguồn explicit luôn thắng: TranslationService, nguồn đã pin của tài liệu,
   locale explicit/configured của TTS bỏ qua native identification.
4. Chỉ nhận winner thuộc catalog I4U, confidence >=0.80, hơn ứng viên thứ hai
   >=0.20. Không loại ứng viên ngoài catalog trước khi xét độ mơ hồ. `und`,
   unsupported, NaN/out-of-range hoặc romanized non-Latin tag → heuristic.
   `zh` không phân biệt hệ chữ nên giữ Traditional nếu heuristic có tín hiệu.
5. Không chạy native cho dưới 12 chữ hoặc dưới 3 từ (ngoại lệ hệ chữ không
   dùng khoảng trắng khi đủ 12 chữ). Có dấu Pali Roman/macron/dấu kết hợp
   đặc trưng → giữ heuristic. Đây là **guard bảo thủ**, không phải bộ nhận
   dạng Pali; văn Pali ASCII vẫn mơ hồ và cần chọn nguồn thủ công.
6. Mỗi request tối đa 1.000 Unicode scalar, deadline caller 900 ms, tối đa
   một native request đang chạy. Trùng mẫu dùng chung future; mẫu khác trong
   khi bận dùng heuristic, không xếp hàng vô hạn. Timeout không đóng client
   còn chạy; backend luôn close khi hoàn thành/thất bại. Nếu native treo mãi,
   phần còn lại của phiên tiếp tục heuristic thay vì tạo client mới vô hạn.
7. LRU RAM 64 mẫu/kết quả phân bố; không persist, log hay gửi văn bản qua mạng.
   Cache giữ hypotheses, không giữ fallback của caller trước. Kết quả đến
   sau timeout chỉ thuộc cache của mẫu gốc, không trực tiếp sửa UI/tài liệu.
8. TranslationService: Auto nhận dạng trước khi chọn source/cache/engine;
   explicit không gọi native. Getter đồng bộ chỉ đọc cache đã có.
9. TranslationMixin: làm ấm mẫu tài liệu và dòng khi người dùng bấm dịch,
   recheck run id/mẫu nội dung sau await, nhận dạng từng dòng trước khi gọi
   engine; giữ retry thiếu model đúng một lần và không retry nguồn explicit.
   Đổi tài liệu/pin/đích/cancel khi đang đợi không được áp kết quả muộn.
10. TTS facade: chỉ đường Auto của `speak`/`synthesizeToFile` dùng tầng mới;
    `speak` kiểm playback epoch ngay sau await. Đường đọc đã truyền locale
    explicit (ví dụ PlaybackEngine dùng metadata dòng) giữ nguyên quyết định
    đó, KHÔNG tự coi mọi locale explicit là Auto.

## Ranh giới và đánh đổi

- Không thêm màn/nút/chuỗi UI, không đổi catalog 26 ngôn ngữ, SM-2 hoặc audio FFI.
- Không tự dịch chrome UI, không suy đoán ngôn ngữ nguồn theo locale giao diện.
- Không thay bộ phân đoạn hỗn hợp đồng bộ: tài liệu nhiều thứ tiếng vẫn giữ
  guard bảo thủ hiện tại. Classifier theo đoạn không phân tích code-switching
  hoàn hảo; việc phân đoạn sâu hơn cần bộ dữ liệu và review riêng.
- Chuẩn hóa/pivot dịch và model support không đồng nghĩa language-ID support.
- Có độ trễ cold-start tối đa deadline mỗi mẫu được gọi; bận/thiếu native trả
  heuristic. Không hứa latency/chất lượng/pin khi chưa đo trên máy.
- Dấu Pali guard có thể bỏ qua cả văn bản Latin khác dùng macron; chủ ý thà
  bỏ lỡ refinement hơn đổi sai ngôn ngữ. Không hứa Pali ASCII được bảo vệ.
- Model bundled làm tăng binary; cần so kích thước Android/iOS trước release.
- Chưa thay các caller đồng bộ khác (recitation, writing, mixed segmenter).
- Không bật GenAI/AICore hoặc tự chuyển sang cloud khi không hỗ trợ.

## Kiểm chứng

- `test/tts/auto_language_identifier_test.dart`: acceptance, confidence/margin,
  unsupported/und, Pali/short input, Unicode, cache, concurrent/timeouts,
  missing native, real plugin adapter với fake channel và close lifecycle.
- `test/translation/auto_language_integration_test.dart`: service Auto/explicit,
  document Auto/pinned, same-language guard, mixed lines, cancel/new document/
  pin trong khi đợi; wiring pin TTS epoch (không giả là playback test thật).
- Hai suite nối vào job `Read actions + mixed-language tests` và job độc lập
  `mlkit-language-regressions` của app_analyze.
- Chạy lại hồi quy nguồn dịch, locale và TTS hiện có; QA thiết bị theo PLAN-064.

## Nguồn tham khảo

- https://developers.google.com/ml-kit/language/identification
- https://pub.dev/api/packages/google_mlkit_language_id/versions/0.14.0
- https://github.com/flutter-ml/google_ml_kit_flutter/tree/f29f844e84221aea0ecd20bc42e81c8f48aae618/packages/google_mlkit_language_id

## Lịch sử

- 2026-12-03 | triển khai ban đầu `dcb4357` | agent `arena/2e233497-in4up` |
  native optional + policy + wiring service/mixin/TTS + test; chờ CI/QA.
- 2026-12-03 | review bổ sung | preflight Auto hiện busy/cancel được ngay,
  chống double-click; thêm test đổi đích. CI đầu resolve/analyze/web compile
  qua, TTS test có marker signature đồng bộ cũ; sửa marker theo async và
  thêm job ML Kit riêng (không phụ thuộc các bước legacy phía trước).
- 2026-12-03 | `96231be` | CI app_analyze run 47185237985 **success 6/6**,
  gồm hai suite mới, source explicit/Auto, mixed, Edge TTS/routing và hồi quy
  OCR/PDF/Read/locale/Knowledge/review-audio/web compile. Chưa build native
  Android/iOS hoặc QA máy thật; không đồng nhất CI host với nghiệm thu model.
