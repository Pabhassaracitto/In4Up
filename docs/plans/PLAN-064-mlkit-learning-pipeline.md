# PLAN-064 — ML Kit cho vòng học Đọc → Hiểu → Nhớ

- Nguồn: owner, thảo luận và yêu cầu triển khai ngày 2026-12-03.
- Điều phối: agent `arena/2e233497-in4up`.
- Theo dõi: `docs/project/KANBAN.md` — `MLKIT-LANG-001`, `MLKIT-STUDY-001`,
  `MLKIT-SCRIPT-001`, `MLKIT-GENAI-001`.
- Quyết định P1: [ADR-0074](../adr/0074-optional-mlkit-language-identification.md).
- Không tự bump version, tạo release, triển khai web, bật cloud hay thêm tab.

## 1. Khảo sát đã thống nhất

### Có sẵn trong repo (đã đọc code, không phải nghiệm thu thiết bị)

| API | Code | Hành động |
|---|---|---|
| Text Recognition v2 | `lib/features/ocr/ocr_service.dart` — Latin | Giữ nền; mở rộng có chọn lọc |
| Document Scanner | `ocr_flow.dart`, `ocr_precheck.dart`, `ocr_scan_guard.dart` | Hoàn thiện trải nghiệm; không thay lớp chống crash |
| Translation | `translation/engines/mlkit_engine.dart`, pack catalog/downloads | Cải thiện ngôn ngữ nguồn; không tạo engine thứ hai |
| Subject Segmentation | `background_removal/mlkit_background_remover.dart` | Tiếp tục tích hợp ảnh flashcard, không thêm màn rời |

### Thứ tự chốt

1. **Language Identification:** bổ sung Auto dịch/TTS, không ghi đè lựa chọn.
2. **Quét sách thành bài học:** quét → OCR → kiểm tra/sửa → Đọc → nghe/dịch →
   lưu từ/ngữ cảnh → mở lại đúng nguồn; ưu tiên tiến độ/hủy/thử lại và provenance.
3. **OCR đa hệ chữ:** bổ sung có chọn lọc theo nhu cầu. Phạm vi đề xuất lần đầu
   là **Chinese + Devanagari**, Latin vẫn mặc định. Đây là phạm vi triển khai
   ban đầu do agent đề xuất từ nhóm ngôn ngữ ưu tiên hiện có, không phải owner
   đã xác nhận thứ tự thị trường. Japanese/Korean để đợt sau, không tải tất cả.
4. **GenAI:** thử nghiệm engine optional sau, không phụ thuộc bắt buộc.

### Hướng xếp sau

- Digital Ink: nhập từ bằng nét vẽ trên màn hình, KHÔNG phải OCR ảnh chữ viết tay;
  chỉ ưu tiên khi mở rộng học viết.
- Image Labeling: gợi ý nhãn để tạo flashcard; cần người dùng xác nhận nghĩa.
- Tách nền: hoàn thiện trong editor đang có thay vì tính năng độc lập.
- Face/mesh/pose: không có bài toán cốt lõi; không dùng để suy diễn tập trung
  hoặc chấm phát âm.
- Smart Reply, barcode/QR, entity extraction: chỉ làm khi có nhu cầu cụ thể;
  entity extraction không phải phân tích ngữ pháp/thuật ngữ Phật học.

## 2. P1 — Auto language identification (đang thực hiện)

**Phạm vi đã code:** native mobile lazy + confidence/margin/short/Pali guards,
RAM cache giới hạn và coalescing/timeout; nối TranslationService, Auto nguồn
trong TranslationMixin và Auto tại TTS facade. Getter/build không gọi native.
Chi tiết và hạn chế ở ADR-0074. Không tuyên bố mọi caller TTS/viết/recitation
đã chuyển sang ML Kit; locale đã được truyền explicit vẫn được tôn trọng.

### Cổng nghiệm thu tự động

- [x] Resolve package đúng 0.14.0, analyze không error (CI 47185237985).
- [x] Hai suite `auto_language_identifier_test`, `auto_language_integration_test` (job ML Kit riêng xanh).
- [x] Hồi quy nguồn dịch explicit/Auto, mixed-language, Rule 5/locale, TTS (wide job và job riêng xanh).
- [ ] Review độc lập đối với race khi đổi tài liệu/cancel/pin/target/dispose.

### QA thiết bị (chưa thực hiện)

1. Android + iOS: mở app offline lần đầu, không có tải model-ID lúc bootstrap;
   thử Auto với đoạn EN/VI/FR/DE/HI/ZH, quan sát ngôn ngữ nguồn và giọng đúng.
2. Chọn nguồn thủ công EN; câu ngắn giống DE không được đổi nguồn/tải gói DE.
3. Pali có dấu, từ đơn và câu mơ hồ: không tự áp native winner; chọn thủ công
   khi cần. Pali ASCII không có cam kết được nhận diện chính xác.
4. Trong khi chờ: dừng đọc/cancel dịch, đổi tài liệu/đích/pin nguồn; không phát
   hoặc ghi bản dịch muộn vào tài liệu mới.
5. Desktop/web: không MissingPluginException, không hiện nút tải model-ID.
6. Đo cold/warm latency, APK/IPA delta, RAM/pin và lựa chọn giọng. Đo trên máy
   yếu; timeout/fallback phải dùng được. Không coi fake backend là đo ML thật.
7. Sau OCR nạp vào Đọc: Auto dùng nội dung đã được người dùng sửa, không tự
   gắn nguồn explicit từ một phỏng đoán.

## 3. P2 — Quét sách thành bài học (chưa triển khai trong nhánh này)

Prompt giao việc: [MLKIT-STUDY-001](../../docs/prompts/PROMPT_AGENT_MLKIT_STUDY_PIPELINE.md).

Phải audit lại code hiện hành: OCR đã có cancellation, scanner guard, batch
PDF và lớp AI refine; không làm lại tính năng chỉ vì tài liệu cũ chưa cập nhật.

- Lập ma trận Camera/Scanner/Gallery/PDF × một/nhiều trang × sửa/hủy/lỗi/reopen.
- Xác định chính xác ngõ mất nguồn: nhiều ảnh ghép text nhưng chỉ giữ một path,
  ảnh tạm scanner, bitmap PDF không có localPath, page/rect không bền.
- Chốt ADR bổ sung trước khi đổi persistence/provenance. Giữ dữ liệu người
  dùng cũ và nguồn PDF y-up; dùng helper geometry hiện có, không đổi quy ước.
- Dữ liệu OCR không tự ghi đè nguồn; có preview/sửa trước khi nạp.
- Bản sửa tay và metadata từng trang cần được giữ khi reopen; không giả vờ
  "mở đúng nguồn" nếu chỉ quét lại toàn bộ và mất vị trí.
- Hủy giữa trang không âm thầm bỏ những trang đã xong; hỏi giữ kết quả một phần
  hoặc bỏ theo UX đã review. Trạng thái tiến độ/hủy không crash khi rời màn.
- Scanner không dùng được → hướng dẫn chọn ảnh, không bypass guard GMS/RAM.

Không tự commit ảnh mẫu cá nhân, PDF thật hoặc dữ liệu nhạy cảm vào Git.

## 4. P3 — OCR đa hệ chữ (chưa triển khai trong nhánh này)

Prompt giao việc: [MLKIT-SCRIPT-001](../../docs/prompts/PROMPT_AGENT_MLKIT_OCR_SCRIPTS.md).

- V1: `latin`, `chinese`, `devanagari`; default Latin, lựa chọn theo request,
  không mutable global có thể làm thay script của tác vụ đang chạy.
- Adapter enum/script thuần của app; không leak enum plugin khắp UI/provider.
- Audit đủ ba đường file/files/bitmap và PDF batch; không bỏ sót một path.
- Native dependencies Android/iOS có thật cho script đã bật; enum tồn tại
  không có nghĩa model đã được link. Không nâng package tràn lan.
- Đánh giá kích thước: so baseline/release-size guard; không hứa zero MB.
- Bộ mẫu synthetic EN/VI/Pali dấu + Chinese/Devanagari; QA thiết bị thật cho
  dấu, xuống dòng, thứ tự khối; giữ ô sửa cho OCR sai.
- Không tuyên bố hỗ trợ Sinhala/Myanmar/Thai vì có Devanagari; Pali Roman
  không phải ngôn ngữ được ML Kit bảo đảm chất lượng.

## 5. P4 — GenAI optional (chỉ lưu hướng, chưa bật)

- Tìm theo ý nghĩa trong ghi chú/bài đọc/kiến thức: giá trị dài hạn cao,
  nhưng ML Kit Embeddings hiện cần AICore Developer Preview theo tài liệu.
- Hiệu đính/viết lại cho Write Studio, tóm tắt cho Hiểu: engine bổ sung khi
  runtime xác nhận máy/ngôn ngữ hỗ trợ. Nhận xét sau khi người học nộp bài;
  không biến bài tập thành nút làm hộ.
- Summarization hiện liệt kê EN/JA/KO và input <4.000 token; không hứa tóm tắt
  VI/Pali bằng API này. Bài dài cần chia đoạn và giữ liên kết nguồn.
- STT/TTS/speech translation: chỉ thêm engine Android khi benchmark thắng
  hoặc bổ sung coverage thực; không thay Whisper/Sherpa/Piper vì API mới.
- Không đồng nhất hỗ trợ các API GenAI với OCR/Translation truyền thống.
  AICore có ma trận thiết bị/model/language, quota và điều kiện riêng.
- Không âm thầm gửi cloud khi local không hỗ trợ; không hứa offline ngay khi
  model chưa được chuẩn bị. Kiểm tra điều khoản/attribution từng API.

## 6. Phối hợp agent

Agent điều phối sở hữu language-ID, ADR-0074, PLAN/KANBAN và pubspec chung.
Hai prompt OCR là **bàn giao sẵn sàng**, không phải bằng chứng đã có agent khác
đang chạy. Owner có thể mở hai phiên Arena và dán prompt tương ứng.

- Lane A sở hữu service/script/native model config + picker độc lập.
- Lane B audit/provenance/flow/reopen. Làm audit song song; nối script vào
  flow **sau khi** hợp đồng lane A sẵn sàng. Không cùng sửa `ocr_service.dart`.
- Mỗi agent làm trên nhánh phiên của chính mình, không switch/create branch.
- Agent con không sửa PLAN/KANBAN/pubspec version; báo cáo append trong
  `docs/project/card_updates/<ID>.md`. Dependency pubspec do điều phối tích hợp
  nếu thật sự cần; không mở PR tự merge hay phát hành.
- Không có quyền khởi chạy Arena agent thứ hai từ phiên này; xuất prompt
  không đồng nghĩa đã giao thực thi thành công.

## 7. Nguồn đã đọc (2026-12-03)

- https://developers.google.com/ml-kit?hl=vi
- https://developers.google.com/ml-kit/language/identification
- https://developers.google.com/ml-kit/vision/text-recognition/v2/languages
- https://developers.google.com/ml-kit/language/translation
- https://developers.google.com/ml-kit/genai
- https://developers.google.com/ml-kit/genai/summarization/android
- https://developers.google.com/ml-kit/genai/embedding/android
- https://developers.google.com/ml-kit/genai/speech-recognition/android

Các giới hạn SDK thay đổi theo thời gian; kiểm lại tài liệu/version/runtime
trước mỗi đợt. Dịch offline phù hợp dịch thông thường, không là đáp án chuẩn
cho kinh văn; non-English pair dùng English trung gian có thể mất nghĩa.

## 8. Lịch sử / bằng chứng

- 2026-12-03 | owner chấp thuận tiến hành; bắt đầu P1, lưu roadmap và xuất hai
  prompt cho P2/P3. `dcb4357` là implementation đầu tiên; CI
  https://github.com/Pabhassaracitto/In4Up/actions/runs/47183584788 đang chờ.
- 2026-12-03 | review tiếp: bổ sung busy gate cho preflight native, chống bấm
  dịch hai lần, test đổi đích trong khi chờ; thêm job CI độc lập để test mới
  không bị skip khi step legacy phía trước lỗi. Run đầu fail TTS source-scan:
  marker `String _resolveLanguage` đã thành `Future<String>`; cập nhật marker
  và giữ nguyên assertion dispatch Edge, chờ run kế tiếp xác nhận.
- 2026-12-03 | `96231be` | [CI 47185237985](https://github.com/Pabhassaracitto/In4Up/actions/runs/47185237985)
  **success 6/6**: ML Kit regressions, wide analyze/locale/OCR/PDF/TTS/Read,
  Knowledge, Vocabulary, review/audio và web compile. Workflow Read translation
  regression cũng xanh. Workflow có tên Deploy web đã build thành công nhưng
  **step Publish bị skip** trên nhánh này (chỉ main được publish); không deploy.
- 2026-12-03 | Docs stats guard phát hiện số liệu README chưa tăng theo code/
  ADR/PLAN/card mới: refresh riêng khối số liệu nhánh hiện tại bằng kết quả đo
  `tool/refresh_readme_stats.py`, giữ snapshot lịch sử bên dưới. QA thiết bị,
  native Android/iOS build, binary delta/latency/pin và review độc lập vẫn mở.
