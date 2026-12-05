# ADR-0090 — Đồng bộ chiều về Vườn Nhớ, kho bằng chứng Đầu ra 6 kỹ năng và Bản đồ Năng lực hợp nhất

- Ngày: 2026-12-02
- Trạng thái: Implemented — chờ CI, review và QA thiết bị.
- Kế thừa: ADR-0001 (Golden Rule #2), ADR-0015, ADR-0018, ADR-0019, ADR-0025, ADR-0048, ADR-0085, ADR-0086.

## Bất biến

- Không gộp, chép hoặc trung bình lịch sử SM-2 của 3 kỹ năng đầu vào (`Hiểu`, `Nghe`, `Đọc`).
- Không làm bẩn schema JSON của `WordEntry` hoặc sinh giả điểm Output cho từ chưa từng luyện đầu ra (`null` vẫn là `null`).
- Không tự suy diễn biến thể ngữ pháp bất quy tắc ngoài `surfaceForms` đã được người học xác nhận (`ADR-0085`).

## Quyết định

1. **Đồng bộ chiều về Vườn Nhớ → `VocabularyProvider` (`VocabularyBridge.syncMemoryReview`)**:
   - Khi chấm thẻ ở Vườn Nhớ (`gradeCurrentCard`, `rateGardenWord`), kết quả được phản chiếu về `WordEntry` tương ứng (ưu tiên khớp `vocab_<id>`, fallback `formIndex.exact` hoặc từ duy nhất không mơ hồ theo `ADR-0086`).
   - Tuân thủ tuyệt đối Golden Rule #2 (`ADR-0001`, `ADR-0048`): thẻ thị giác chỉ cập nhật `understandData` (hoặc `readData` khi bật lật nghĩa trước), **không bao giờ chạm `listenData`**.
   - Gán `entry.lastReviewed = updated.lastReviewedAt` để bộ đồng bộ hai chiều (`syncMemoryItemWithWordEntry` & `computeUnifiedRememberCounts`) hội tụ tức thì, không lặp vô hạn.

2. **Kho bằng chứng Đầu ra độc lập (`VocabularyOutputStore` + `SixSkillOutputPracticeSheet`)**:
   - Lưu vector EMA đầu ra (`useForm`, `useSentence`, `speak`, `write`) trong Hive box phụ `vocabulary_output_v1` theo `wordEntry.id`, nối trực tiếp vào `VocabularyMasteryProjection(outputByWordId: ...)`.
   - Phòng luyện đầu ra 3 ngăn (`Dùng · Nói · Viết`) dùng `UseClozeEngine` (kèm so khớp Unicode an toàn cho chữ phi Latinh), biến thể từ `word.surfaceForms` đã xác nhận (`ADR-0018` `useIsPartial`), `WordSpeakCheckController` + `SpeakScorer`, và `WriteScorer`.
   - Mở khóa hoàn chỉnh tam giác Output trên `HexagramPainter`, huy hiệu phân loại 8 hình mẫu học tập (`ArchetypeClassifier`), khoảng cách `Hiểu ↔ Dùng`, và biểu đồ phân tán `CollectionScatterPainter`.

3. ** Khắc phục nghịch lý tâm `TriangleTab` & tương tác trực tiếp `SkillTriangle`**:
   - Tách hàm thuần `computeTriangleMapOffset`: các từ cân bằng (`u ≈ l ≈ r`) được neo dọc theo **Trục Cân bằng trung tâm** theo mức thành thạo tổng thể (0% Điểm mù ở nửa dưới tâm, 100% Thành thạo ở nửa trên tâm), chấm dứt hiện tượng đè chồng `(0,0,0)` lên `(1,1,1)` mà vẫn gom đúng cụm cho các từ cùng mức điểm.
   - Bổ sung bộ lọc nhanh theo vùng năng lực trên bản đồ, nhúng ngữ cảnh câu lưu vào thẻ Đánh giá nhanh `Đọc`, và mở cử chỉ chạm/kéo trực tiếp trên `SkillTriangle(interactive: true)`.

4. **Không gian Bản đồ Năng lực hợp nhất (`VocabMasteryAtlasScreen`)**:
   - Hợp nhất 5 góc nhìn bổ trợ (`Venn`, `Sáu kỹ năng`, `Tam giác`, `Word Map`, `Đồ thị từ`) dưới một thanh chuyển 1 chạm chuẩn Apple HIG khi mở từ `MainShell`, giữ nguyên các widget thành phần độc lập để tương thích ngược toàn bộ test hiện hữu.
   - Nút `Âm mục` trên thanh công cụ Tab Nhớ chuyển thẳng sang phân đoạn `soundGlossary` tại chỗ thay vì đẩy thêm màn hình trùng lặp; đồng bộ dải nền tối OKLCH cho `ReviewTab` và `StatsTab`.
