# PLAN-065 Phase 4 · S4 — Home widget thẻ SRS: báo cáo lát

> Lát này là **Phase 4 S4** (widget thẻ SRS). Không nhầm với
> `PLAN-065-S4-bao-cao-lat.md` (lát S4 Phase 2, `.xlsx`).

**Branch:** `arena/1d033b16-in4up` (tên `phase4/s4-home-widget-cards` không dùng được — tên nhánh cố định của phiên).
**Phạm vi đã chốt:** THU HẸP (owner chọn 2026-01-02).
**Commit:** `a7c9b5c` (test) · `8d52d0b` (ci). Không có commit `feat`.

## 1. Khảo sát: phần đã có sẵn

- Lật thẻ trên widget đã hoạt động: `FlashcardSrsWidgetProvider.kt` (lật tại chỗ, next, chấm 3 nút, hoàn tác), layout `widget_flashcard_srs.xml` có vùng chạm lật và 3 trục Hiểu/Nghe/Đọc tách riêng. iOS `FlashcardSrsWidget.swift` có tương đương.
- Receiver khai báo trong Manifest với đủ 7 action; khổ `widget_flashcard_srs_info.xml`: 4×2 ô, minWidth 250dp.
- Nguồn thẻ: `WidgetSnapshotBuilder` lấy `vocab.dueWords` (đã loại thẻ rút khỏi widget), tối đa 8 thẻ, ngân sách 8 KB.
- Đồng bộ sau duyệt: `applyWidgetOutcomeToEntry` đẩy `nextReview` sang tương lai; `applyWidgetQuickOutcome` và `applyMemoryReviewOutcome` gọi `notifyListeners()`; `HomeWidgetSyncCoordinator` (gắn tại `main_shell.dart:319`) debounce 800 ms rồi đồng bộ lại.

Kết luận: không viết cơ chế lật mới. Lát chỉ còn test và invariant.

## 2. Đã làm

- `test/home_widgets/flashcard_srs_s4_test.dart`:
  - Thẻ đến hạn đi vào `srs.deck` với ba điểm kỹ năng tách biệt.
  - Chấm «Đã thuộc» ⇒ thẻ biến mất, số đến hạn giảm đúng 1.
  - Chấm «Để sau» ⇒ thẻ rời deck.
  - Chấm trên widget không chạm trục Nghe (Quy tắc vàng #2).
  - Snapshot trước/sau cùng schema, vẫn trong ngân sách 8 KB.
  - Invariant Manifest: receiver exported, đủ 7 action khớp Kotlin, `meta-data` trỏ đúng info xml.
  - Invariant khổ widget: 4×2 ô, minWidth/minResizeWidth 250dp, `home_screen`.
- `.github/workflows/home_widget_s4_tests.yml`: lane mới, chạy file trên + `quick_add_word_contract_test.dart` + `test/files/home_widgets_test.dart`.

## 3. Kiểm chứng

| Hạng mục | Kết quả |
|---|---|
| Lane `home-widget-s4` (test mới + hồi quy home_widgets) | ✅ **success** — run `53291827154` @ `8d52d0b` |
| `tool/design_lint.py` | ✅ exit 0 (không có UI mới) |
| Design guard | ✅ success — run `53291826971` |
| Deploy web | ✅ success — run `53291826975` |
| App Analyze + Locale (wide oracle) | ❌ failure — run `53291827004` @ `8d52d0b` |

**Về wide oracle đỏ:** job `analyze-and-locale-test` và `vocabulary-form-regressions` đỏ. Đây là nợ đã biết của repo (`test/cabin/cabin_vocab_bridge_test.dart:58`, cabin date-bomb), không do lát này. Tuy nhiên trong phiên này **không đọc được annotation từng dòng** để xác nhận đúng dòng đó; mới đối chiếu theo mẫu đỏ đã ghi ở lát S4 Phase 2. Cần kiểm tra log artifact để khẳng định. Không sửa cabin date-bomb.

**Về số test đã pass:** job báo success nhưng log từng test không tải được qua API, nên chưa ghi được số lượng test cụ thể.

## 4. Phát hiện chưa sửa

- **Thẻ chưa ôn đủ ba trục có thể quay lại sau «Để sau».** Thẻ chỉ rời deck khi cả ba trục đều chưa đến hạn. `applyWidgetOutcomeToEntry` chỉ đẩy trục Hiểu, và trục Đọc khi đã đến hạn. Nếu trục Nghe chưa từng được ôn (`nextReview == null`), thẻ vẫn `isDue` sau khi đồng bộ và quay lại deck. Native đã ẩn tạm (optimistic), nhưng sau đồng bộ thẻ có thể hiện lại. Test mới cố ý dùng fixture có ba trục đã lên lịch để không khoá hành vi này. Sửa đòi hỏi quyết định về ngữ nghĩa «đến hạn» (chạm vào scheduler/dueness), nên nằm ngoài phạm vi thu hẹp. Cần owner quyết.
- Native `again` hiện lại theo thiết kế hai nhịp — không phải lỗi.

## 5. Nợ QA (cần máy thật, không tự tuyên bố đạt)

- Widget render đúng khổ 4×2 và 250dp trên máy Android thật.
- Chạm lật, chuyển thẻ, chấm nhanh và hoàn tác trên màn hình chính thật.
- Sau khi chấm trong app, widget cập nhật sau debounce 800 ms hoặc khi app vào nền.
- Luồng journal native → Flutter (`drainSrsJournal`) chưa có test tự động; cần xác nhận trên máy.
- Đường debounce/channel của `HomeWidgetSyncCoordinator` chưa có test tự động (cần BuildContext và plugin).
