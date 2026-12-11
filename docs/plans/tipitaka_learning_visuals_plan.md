# Tipiṭaka — Kế thừa thị giác học tập từ tab Đọc (Plan TPI-LEARN-001)

> Nguồn: owner 2026-11-29. Tiếp nối `TPI-DISPLAY-01/02/03` (xong) và
> `TIPI-PERF-01` (đang làm). Hai nội dung trong yêu cầu này:
>
> 1. **Chẩn đoán "mở Tipiṭaka mỗi lần lại tạo chỉ mục rất lâu"** — phần A.
> 2. **Kế hoạch kế thừa năng lực tab Đọc vào Tipiṭaka**, ví dụ *đổi màu
>    dễ–khó* để hỗ trợ nhận diện học tập — phần B (trọng tâm).

---

## 0. Tóm tắt (TL;DR)

- **Chậm mở** không nằm ở Flutter hay dung lượng DB, mà ở (a) cache mục lục
  chỉ nằm trong RAM nên **mỗi lần mở app đều quét lại**, và (b)
  `ensurePerformanceIndexes` **tạo lại index SQLite mỗi lần khởi động** với DB
  ≤ 250k đoạn (memo theo process). Cả hai đã được dự báo ở mục
  *"6. Việc còn lại"* của `docs/plans/tipitaka_performance_plan.md` — phần A chỉ
  xác nhận nguyên nhân và gán việc.
- **Kế thừa thị giác học tập** nên **tái dùng** bảng màu FSRS/ReviewState đã có
  sẵn trong `features/learn_by_heart` — **không phát minh lại**. Tipiṭaka đã
  có sẵn cầu nối `TipitakaLearnByHeartService` và reader đã `context.read<
  LearnByHeartProvider>()` (reader_screen.dart:932), nên chỉ thêm *lớp hiển
  thị* màu, không đổi schema hay FSRS.
- Hai trục màu: **(1) Độ thành thạo** (`ReviewState`: Mới→Đang học→Đang ôn→Cần
  củng cố→Học lại) và **(2) Dễ–Khó** (`FSRSRating` ease + `fsrsParams.
  difficulty`). Yêu cầu "đổi màu từ dễ khó" khớp trục (2); "hỗ trợ nhận diện
  học tập" khớp trục (1). Cả hai dùng chung một cơ chế tô màu.

---

## PHẦN A — Chẩn đoán "mở chậm / tạo lại chỉ mục"

### A.1. Bằng chứng code (đã đọc)

| Hành vi | Vị trí | Nhận xét |
|---|---|---|
| Mở thư viện (`_load`) | `library_screen.dart:185` | STEP 1 vẽ từ snapshot (1 `stat()`) ⇒ paint tức thì. STEP 2 gọi `openReady()` + `getCollections` + `getCatalogIndexBooks` + `availableLanguages`. |
| Cache mục lục chỉ trong RAM | `db_service.dart:122` `_clearCatalogCaches`, `_collectionsCache`/`_catalogIndexCache` (không persist) | **Mất khi app bị giết**. Mở app lại ⇒ query lại dù snapshot có sẵn. |
| Tạo index trên đường mở | `ensurePerformanceIndexes` (`db_service.dart:357`), gọi `unawaited` trong `_runPrewarm` (`:320`) | Memo `_performanceIndexMemo` chỉ theo **process**. Mỗi lần khởi động app với DB ≤ 250k đoạn đều `CREATE INDEX` lại. Với DB nhỏ (demo ~10k) nhanh; DB trung bình (100–250k) có thể vài trăm ms–giây và block connection duy nhất nếu reader mở trước khi xong. |
| Quét ngôn ngữ mỗi cold start | `_detectLanguages` (`db_service.dart:2933`) gọi `_hasText` 5 lần | Mỗi cột rỗng ⇒ full scan. Đã có persist theo fingerprint (`tipitaka_perf_cache.dart`), nhưng chỉ rescue được *sau* lần đầu; mở app mới vẫn quét nếu prefs thiếu. |
| `prewarm()` chỉ chạy từ tab Đọc | `read_mode_screen.dart:169` `unawaited(TipitakaDb.prewarm())` | Nếu user mở Tipiṭaka bằng deep-link / "Tam Tạng" **trước** khi vào tab Đọc ⇒ STEP 2 chạy với cache lạnh. |

### A.2. Kết luận

"Mỗi lần mở lại tạo chỉ mục rất lâu" = tổ hợp (a) + (b): **mỗi lần mở app**,
toàn bộ cache RAM bị reset ⇒ quét lại mục lục/ngôn ngữ, và (với DB ≤ 250k)
`CREATE INDEX` chạy lại. Trên DB lớn (>250k) index bị *bỏ qua* nên thường êm,
nhưng DB demo/trung bình thì thấy rõ.

### A.3. Kế hoạch sửa (gán vào TIPI-PERF-01 "Việc còn lại")

1. **Ghi metadata tại import** (root fix): trong `_createSchema`/`_installImportTarget`
   thêm bảng `tipitaka_meta` lưu `languages`, `segment_count`,
   `has_structural_titles`, `index_built`. `availableLanguages`/`_hasStructuralTitles`
   đọc meta trước, chỉ fallback query khi meta thiếu. → xóa mọi full scan cold start.
2. **Không tạo index trên đường mở**: `ensurePerformanceIndexes` chỉ chạy khi
   (a) import (đã làm) hoặc (b) nút **"Tối ưu dữ liệu"** trong Quản lý dữ liệu
   (progress bar, chạy ngoài UI thread). Thêm cờ `index_built` theo fingerprint
   trong `TipitakaPerfCache` để không bao giờ tạo lại.
3. **Persist nhẹ mục lục**: snapshot collections/books đã lưu (`TipitakaLibraryStateStore`)
   — giữ nguyên; chỉ đảm bảo `prewarm` luôn chạy trước khi Tipiṭaka hiện (gọi
   `prewarm()` từ entry point của Tipiṭaka, không chỉ tab Đọc).
4. **Đo lại** bằng `test/tipitaka_open_performance_test.dart` mở rộng: cold
   start DB 600k ⇒ 0 full scan, 0 `CREATE INDEX`.

> Chi tiết đã có sẵn ở `docs/plans/tipitaka_performance_plan.md` mục 6 — phần này chỉ
> xác nhận nguyên nhân và gán việc, **không nhân bản** kế hoạch.

---

## PHẦN B — Kế thừa thị giác học tập từ tab Đọc vào Tipiṭaka (trọng tâm)

### B.1. Nguyên tắc

- **Tái dùng, không tái phát minh.** Bảng màu học tập đã chuẩn hoá ở
  `features/learn_by_heart`. Tipiṭaka chỉ *hiển thị* lại trạng thái đó trên
  sách/đoạn, thông qua `LearnByHeartItem.sourceAnchor`.
- **Không đổi schema DB, không đổi FSRS/SM-2, không đổi API công khai**
  `TipitakaDb`. Chỉ thêm widget + 1 trường settings (như `apparatusInline`
  đã làm trong `reader_appearance.dart`).
- **Phân biệt với highlight.** Reader đã có highlight màu xanh lá/xanh
  dương/hồng/vàng (`_highlightColor`, reader_screen.dart:2143). Màu học tập
  phải nằm ở **viền/dot trái (study rail)** hoặc badge nhỏ, không đụng nền
  highlight.

### B.2. Bản đồ tài sản có thể kế thừa (đã xác minh)

| Tài sản | Vị trí | Dùng cho Tipiṭaka |
|---|---|---|
| `ReviewState` + `.color`/`.displayName`/`.icon` | `learn_by_heart/models/review_state.dart` | Trục **Độ thành thạo**: Mới(xanh)/Đang học(hổ phách)/Đang ôn(xanh lá)/Cần củng cố(đỏ)/Học lại(tím). |
| `FSRSRating` + `.color`/`.label` | `learn_by_heart/models/fsrs_models.dart:23` | Trục **Dễ–Khó (ease)**: Dễ(xanh dương)/Được(xanh lá)/Khó(cam)/Quên(đỏ). |
| `fsrsParams.difficulty` (1.0–10.0) | `fsrs_models.dart:103` | Thang độ khó liên tục cho heatmap đoạn. |
| `RecitationCategory.color` | `learn_by_heart/models/recitation_category.dart:54` | Màu theo thể loại (Kinh/Tương ứng/Kệ…) nếu muốn nhóm. |
| `LearnByHeartItem.sourceAnchor` | `learn_by_heart/models/learn_by_heart_item.dart:39` | Khoá nối đoạn Tipiṭaka ↔ mục học. |
| `TipitakaSourceAnchor.stableKey` | `models/tipitaka_source_anchor.dart:40` | `tipitaka:$bookId:$segmentId:$startOffset:$endOffset`. |
| `TipitakaLearnByHeartService` | `tipitaka/services/tipitaka_learn_by_heart_service.dart` | Đã tạo `LearnByHeartItem` từ segment — chứng tỏ luồng lưu đã thông. |
| `context.read<LearnByHeartProvider>()` | `reader_screen.dart:932` | Provider đã có sẵn trong reader ⇒ đọc `allItems` trực tiếp. |

### B.3. Khoá nối (segment ↔ mục học)

`stableKey` chứa offset, nên để tô màu **toàn đoạn** ta dùng khoá tiền tố bỏ
offset:

```
String _segmentStudyKey(int bookId, int segmentId) =>
    'tipitaka:$bookId:$segmentId';
```

Xây map một lần khi mở sách / provider thay đổi:

```
final map = <String, LearnByHeartItem>{};
for (final item in provider.allItems) {
  final a = item.sourceAnchor;
  if (a != null && a.bookId == book.id) {
    map[_segmentStudyKey(a.bookId, a.segmentId)] = item;
  }
}
```

Số lượng mục học thường nhỏ ⇒ map rẻ; rebuild khi `provider` notify hoặc đổi
sách. Không query DB thêm.

### B.4. Vị trí UI

1. **Thư viện (`library_screen`)**
   - Node sách/chương: một **study rail** dọc trái (4px) tô bằng màu tổng hợp:
     ưu tiên trạng thái "Cần ôn/Cần củng cố" nếu có, ngược lại màu của trạng
     thái phổ biến nhất trong sách. Tooltip: "Đã lưu N đoạn · M đã thuộc".
   - Nếu sách chưa có mục học nào ⇒ không vẽ rail (giữ nguyên giao diện cũ).
2. **Reader (`reader_screen`)**
   - Mỗi đoạn: **dot/viền trái 3px** theo `ReviewState.color` của mục học khớp
     khoá. Chạm dot ⇒ bottom sheet: trạng thái, ngày ôn kế, độ khó, nút "Học
     thuộc"/"Mở nguồn".
   - Tuỳ chọn **heatmap độ khó**: thay vì chỉ trạng thái, tô nền mờ theo
     `fsrsParams.difficulty` (xanh dương dễ → đỏ khó). Đây là trục "đổi màu
     dễ khó" đúng nghĩa.
3. **Settings reader (`reader_appearance.dart`)** — thêm field (migrate an toàn
   bằng `?? default`):
   - `studyColorMode`: `off` | `mastery` (ReviewState) | `difficulty` (ease/heatmap).
   - `showStudyRail` (bool).
   - Lưu bền trong `SharedPreferences` như `apparatusInline` (reader_appearance.dart:31).
4. **Legend** — một chip/thanh nhỏ giải thích màu (tái dùng `.displayName`/
   `.label` của enum, Rule #5 i18n).

### B.5. Lược đồ triển khai theo pha (mỗi pha = 1 commit logic)

- **B0 — Refactor màu (không đổi UX):** đưa hằng màu highlight hiện tại vào
  `tipitaka_theme.dart`/hằng chung; chuẩn bị chỗ cho study rail. Test:
  `tipitaka_workspace_retention_test` vẫn xanh (không đổi API
  `TipitakaWorkspaceScreen`).
- **B1 — Mastery rail (trục 1):** map `segment→LearnByHeartItem` trong reader;
  vẽ dot/viền + bottom sheet; field `studyColorMode`/`showStudyRail` trong
  `TipitakaReaderAppearance` + migrate default. i18n đủ key.
- **B2 — Difficulty heatmap (trục 2, khớp "đổi màu dễ khó"):** mode `difficulty`
  tô theo `fsrsParams.difficulty`; legend Dễ→Khó. Với đoạn chưa học ⇒ tạm ẩn
  (hoặc xem pha B3).
- **B3 (stretch) — Độ khó nội tại đoạn chưa học:** ước lượng từ tần suất từ
  Pāli (cần dataset tần suất hoặc đếm compound/số âm tiết). **Tách riêng**, vì
  cần dữ liệu ngoài; không block B1/B2.
- **B4 — Thư viện study rail + tổng hợp:** tô node sách/chương theo trạng thái
  học tập của sách.

### B.6. i18n (Rule #5 vàng)

- Mọi nhãn chrome mới = `context.uiText('…')` + key + English trong
  `lib/core/language/priority_ui_overrides.dart` (đã dùng ở reader_screen.dart:501+).
  **KHÔNG** chạy `tool/generate_arbs.py`.
- Key dự kiến: `tipitaka.study.mastery`, `tipitaka.study.difficulty`,
  `tipitaka.study.off`, `tipitaka.study.legend`, `tipitaka.study.review_on`
  (ngày ôn), `tipitaka.study.not_studied`, … + nhãn từ enum (tái dùng
  `ReviewState.displayName`/`FSRSRating.label` đã có sẵn, KHÔNG tạo lại).
- Phải qua `test/tipitaka_dictionary_i18n_coverage_test.dart` (quét ngược
  `lib/features/tipitaka/**`).

### B.7. Test / nghiệm thu

- Đơn vị: map khoá tiền tố khớp đúng segment dù offset khác; `studyColorMode`
  migrate an toàn khi thiếu prefs.
- Widget/golden: rail đúng màu theo `ReviewState`; mode `difficulty` gradient
  đúng; tắt (`off`) ⇒ không vẽ gì.
- Thiết bị: lưu 1 đoạn vào Học thuộc lòng ⇒ mở lại reader thấy dot đúng màu;
  đổi mode trong settings ⇒ giữ sau restart; EN locale không lộ chrome VN.
- Không phá: `tipitaka_workspace_retention_test`, `tipitaka_independent_
  language_import_test`, `tipitaka_dictionary_i18n_coverage_test`.

### B.8. Rủi ro & không đổi

- **Không đổi:** schema DB Tipiṭaka, `TipitakaDb` public API, FSRS/SM-2,
  `TipitakaSourceAnchor` contract (AGENTS.md #3), API `TipitakaWorkspaceScreen`.
- **Nhầm lẫn màu:** study rail dùng viền/dot trái; highlight dùng nền ⇒ tách
  biệt. Nếu dùng heatmap nền, loại trừ đoạn đang có highlight.
- **Perf:** map xây từ `provider.allItems` (RAM, nhỏ). Không thêm truy vấn SQLite
  trên đường đọc.

---

## Đề xuất thẻ KANBAN

```
| TPI-LEARN-001 | Tipiṭaka: kế thừa thị giác học tập từ tab Đọc (màu dễ–khó / độ thành thạo) | 📋 proposed | docs/plans/tipitaka_learning_visuals_plan.md; tái dùng ReviewState/FSRSRating/RecitationCategory; study rail ở library+reader; field studyColorMode trong TipitakaReaderAppearance |
```

Và gán tiếp việc A.3 vào `TIPI-PERF-01` ("Việc còn lại" đã có, chỉ cần thẻ phụ
hoặc checklist): ghi `tipitaka_meta` tại import + cờ `index_built` theo
fingerprint để không `CREATE INDEX` lại mỗi mở app.

## Tiêu chí "xong"

- Mở app nhiều lần ⇒ không full scan, không `CREATE INDEX` lại (A đã xong).
- Trong reader, đoạn đã lưu vào Học thuộc lòng hiện màu theo trạng thái /
  độ khó; legend giải thích; toggle trong settings; giữ sau restart; EN sạch.
- Toàn bộ test Tipiṭaka xanh + `flutter analyze` 0 error + i18n coverage xanh.
