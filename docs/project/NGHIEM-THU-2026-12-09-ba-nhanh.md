# Nghiệm thu 3 nhánh — 2026-12-09

Nguồn: owner chuyển báo cáo thợ. Cổng verify trực tiếp GitHub (`gh api`) trước
khi kết luận. Mỗi mục ghi rõ **đúng / sai / thiếu** thay vì chỉ "đã nhận".

---

## 1. `arena/fcdda5a0-in4up` — ZIPFORMER-LANG-001 · ✅ **NHẬN**

**Đã có thật trên remote** (lần kiểm trước 404 — lần này tip `63522b0a`,
`ahead_by 2`, `behind_by 5`). Nội dung khớp mô tả.

Kiểm từng điểm thợ khai và từng điểm cổng đã dặn:

| Điểm | Kết quả |
|---|---|
| 3 profile mới có size/URL thật | ✅ khớp byte-exact: ZH 50.536.402 B, RU 60.239.942 B, JA+EN 437.969.761 B |
| `isLargeDownload` cho JA+EN (438 MB ≥ 300) | ✅ tự bật, không hard-code |
| **Nhận archive trước heuristic Parakeet** | ✅ đã làm đúng — khối `match exact verified bundle stems` đặt **trước** language heuristics, nên `ru` không còn bị nhận nhầm Parakeet |
| ZH CTC bị chặn ở UI | ✅ `unsupportedCtc` ⇒ disable cả 4 nút (download/import folder/import files), nhãn "Định dạng này chưa được hỗ trợ" |
| Test Flutter chưa chạy | ⚠️ đúng như thợ khai — `test/zipformer_download_confirmation_test.dart` **chưa từng chạy** (môi trường thợ không có Flutter) |
| Job `Bảng màu & token` đỏ | ❌ **KHÔNG phải lỗi của nhánh** — xem mục 4 |

**Nghiệm thu:** nhận vào 251e sau khi cổng đo lại README/KANBAN. Phần chưa
kiểm được (test Flutter + build native) sẽ do CI của 251e chạy hộ.

---

## 2. `arena/2950fe23-in4up` — VOCAB-IMG-002 · ⚠️ **NHẬN MỘT NỬA**

Thợ khai: *"CI chưa chạy; môi trường không có Flutter"*. **Sai** — CI **đã
chạy** và có 2 job đỏ. Verify: commit code `644607b8` có 35 check-run, trong đó
`vocabulary-form-regressions` **failure** và `Bảng màu & token` **failure**.

### 2a. Job `vocabulary-form-regressions` đỏ — **LỖI THẬT CỦA NHÁNH**

Hai test đỏ, cùng file `test/vocabulary/vocab_quick_save_forms_test.dart`:
- `lemma is opt-in, IPA is cleared on change, source example survives`
- `empty canonical text disables save and keep-separate restores source`

**Nguyên nhân chính xác** (không phải flaky):

Test dựng `VocabQuickSaveSheet` trong `MaterialApp` **trần, không có
`ChangeNotifierProvider`** — cả hai test đều vậy (`:10` và `:36`). Widget mới
`VocabImagePicker` **không** gây lỗi ở dòng này, nhưng sheet mới **cao hơn ~130
px** (thêm `Text` nhãn + picker 120 px + `SizedBox(12)`), và `VocabQuickSaveSheet`
là sheet cuộn trong khung test 800×600 ⇒ **hai `ActionChip` gợi ý lemma nằm
ngoài viewport** ⇒ `tester.tap(find.widgetWithText(ActionChip, 'study'))`
(`:24`) ném `StateError: Bad state: No element` (gesture hit-test không tìm thấy
điểm nhấn) ⇒ `pumpAndSettle` gặp exception ⇒ test `-1`, test thứ hai `-2`.

**Cách sửa (khuyến nghị: sửa test, KHÔNG hạ chiều cao picker):**
`tester.ensureVisible(finder)` hoặc `tester.scrollUntilVisible(finder, 200)`
trước mỗi `tap`. Lý do: chiều cao 120 px là quyết định thiết kế hợp lý; test cũ
giả định sai rằng mọi control đều nằm trong viewport.

### 2b. Job `Bảng màu & token` đỏ — **KHÔNG phải lỗi của nhánh**

Chạy `tool/design_lint.py` ở local trên **cả 251e và nhánh** cho kết quả
**giống hệt từng dòng** (2 tương phản + 632 màu Material + 128 chroma). Tức
nhánh **không thêm lỗi màu nào**. Nguyên nhân đỏ: cổng 4 `README stats --check`
(`design_guard.yml:107`) — commit `644607b8` thêm 18 dòng lib mà **không** cập
nhật README ⇒ `467,247 → 467,265`.

### 2c. Lỗi thiết kế — **ảnh KHÔNG BAO GIỜ được lưu**

Đây là lỗi nghiêm trọng hơn cả job đỏ, và cả hai job xanh cũng không bắt được.

`VocabQuickSaveData` có thêm field `imageUrl` và sheet trả về nó
(`:271`), **nhưng 4/5 call site không đọc field đó**:

| Call site | Dùng `details.imageUrl`? |
|---|---|
| `lib/features/cabin/widgets/cabin_vocab_action.dart:37` | ❌ không |
| `lib/features/pdf_reader/widgets/pdf_word_tap_sheet.dart:1082` | ❌ không |
| `lib/features/web_reader/widgets/web_word_tap_sheet.dart:41` | ❌ không |
| `lib/screens/read_mode/sheets/word_actions_sheet.dart:1180` | ❌ không |
| `lib/widgets/selection_save_sheet.dart:296` | ✅ có (chỗ duy nhất) |

⇒ Người dùng chọn ảnh trong Cabin / PDF / Web / Đọc từ, bấm Lưu, **ảnh bị bỏ
im lặng**. Không exception, không log. Đây đúng loại lỗi mà "CI xanh" che mất.

**Kết luận nghiệm thu:** nhận phần `selection_save_sheet.dart` (đã đúng, có gọi
`updateImageUrl` sau khi lưu). **Từ chối** phần `vocab_quick_save_sheet.dart`
cho tới khi nối đủ 4 call site + sửa 2 test.

---

## 3. `arena/6eccfa26-in4up` — AI-MODEL-002 · ✅ **NHẬN (kèm ghi chú)**

8 commit, `ahead_by 8`. Số liệu thợ khai **khớp thật**: run `48223403866` =
`App Analyze + Locale Test` trên `arena/6eccfa26-in4up`, `success`, sha
`92492825`. Design guard trên nhánh: `296e3d2b` → **success**.

Ba điểm cổng phải giữ khi hợp nhất (đã ghi trong AGENT-SYNC của nhánh):
1. **+34 key × 8 locale** (`generated_priority_native_pack.dart` +340 dòng) ⇒
   phải chạy `tool/refresh_readme_stats.py` và đo lại bảng i18n.
2. **Pin `url_launcher_platform_interface: 2.3.2`** trong `pubspec.yaml` —
   đây là seam cho test, **không** được để Dependabot nâng.
3. `KANBAN.md` +24/−7 và `README.md` +7/−7 trên nhánh là **cổng tự ghi lại**,
   không lấy nguyên bản nhánh.

⚠️ **Rủi ro chưa ai kiểm:** nhóm này thêm **336 test mới** (606 + 442 dòng).
"Catalogue không được khai báo thiếu khi chưa kiểm lại có ngày" là luật đã có —
cần rà `ai_local_model_catalog.dart` xem mỗi model có ngày kiểm + URL thật.

---

## 4. Một lỗi hạ tầng phát hiện trong lúc nghiệm thu

**`design_guard.yml` chỉ chạy khi `lib/**` đổi — nên commit chỉ sửa README
KHÔNG được kiểm.** Đó là lý do thợ khai "App Analyze không chạy lại vì path
filter — đúng thiết kế", nhưng cùng lúc **Design guard cũng không chạy**, mà
`Design guard` chính là job giữ `README stats --check`.

Bằng chứng: tip `arena/2950fe23-in4up` (`e5df7a01`, chỉ sửa docs) có **đúng 2
check-run** — `build` success + `build-and-publish` skipped, **không có**
`Bảng màu & token`.

⇒ README lệch số có thể **lọt vào 251e qua một commit docs** mà không job nào
bắt. Đây là lỗ hổng thật, không phải giả định.

**Đề xuất:** thêm `docs/project/KANBAN.md` và `tool/kanban_index.py` vào
`paths:` của `design_guard.yml`, hoặc tách `README stats --check` thành job
riêng với `paths: ['README*', 'lib/**', 'test/**', 'docs/**', 'tool/**']`.
