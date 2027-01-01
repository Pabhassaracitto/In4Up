# PLAN-065 Phase 2 — báo cáo lát S4 (`.xlsx` lưới chỉ-đọc)

> Branch: `arena/c298eada-in4up` (base `662ea87`, tip hub lúc giao việc
> `9d0e913`). Người nhận việc: sub-agent lát S4. Ngày: 2027-01-01.
> Path lát theo prompt: `phase2/s4-xlsx-grid` — **không dùng**: Arena fix
> branch của session này (`arena/c298eada-in4up`, status `active`), integrator
> merge từ branch đó.

## 0. Tóm tắt một đoạn

Spike **NO-GO cho đường đọc ô qua engine** (số đo + trích dẫn rev engine
ghim `da4a929…` ở `PLAN-065-S4-spike-xlsx.md`), nên theo đúng điều khoản
"trượt thì dừng và báo cáo" mình dừng ở spike và báo cáo trước. Owner chốt
đi **R3** (adapter `.xlsx` thuần Dart) và **defer** khóa địa chỉ ô trong
`EvidenceLocator`. Lát được thi công theo R3: reader + màn lưới chỉ-đọc +
test; không đụng Rust, không nới whitelist, không đụng `pdf_geometry`, không
ghi bất kỳ thứ gì xuống file nguồn. CI đã đóng vòng: `plan065_tests.yml` **xanh**
(`53204545509`), burn-in B23 chạy thật với engine **xanh** (`53198845244`),
Design guard **xanh** (`53204625826`); bốn lỗi thật đều do CI bắt, không phải
do soát nội bộ (mục 6).

## 1. Số đo spike (tóm tắt, chi tiết trong file spike)

| Đo | Kết quả |
|---|---|
| Fixture `.xlsx` dựng trong code (công thức + ô text/số + marker) | ✅ ĐẠT — 2 sheet, "Numbers" 4×3, "Notes" 2×2, cache `B4=100`, `C4=1`, `C2=0.4`, `C3=0.6`, marker `IN4UPMARKER` tại A4 |
| Engine mở workbook qua shim | ✅ `DocInfo.kind = sheets`, mỗi sheet một "trang" (`label` = tên sheet, khổ point, rotation 0) |
| Engine đọc **giá trị ô** từ Dart | ❌ shim export 21 hàm C-ABI, **0** hàm `sheet_*` (11 hàm trên `MobileSession` đều là uniffi) |
| `page_plain_text` / `reading_blocks` / `find_in_page` với workbook | ❌ rỗng — `SheetBook::page_text()` trả `PageText::default()` |
| `render_page` với workbook | ❌ chỉ thumbnail "cell fills and grid lines", không có chữ |
| Tool sheet trong bảng headless | ❌ 155 tool, **0** tool sheet/grid/cell/workbook/xls |
| Đường sửa ô | ✅ không tồn tại ở Dart (`sheet_set_cell`/`sheet_command` không được shim bind) → giữ nguyên, không mở |

## 2. Đã làm gì (R3)

| File | Nội dung |
|---|---|
| `lib/features/sheets/services/xlsx_document.dart` | reader OOXML chỉ-đọc: zip qua `package:archive` (dep app đã có), XML scanner tự viết (không thêm dep), sharedStrings (kể cả rich run), `inlineStr`/`b`/`e`/`str`, ô công thức lấy **cache** `<v>` + giữ `<f>` để hiện, địa chỉ A1 + `sheet!ô`, tìm kiếm theo thứ tự đọc, `tableText()` khuôn cố định. Trần 20 000 hàng × 256 cột + cờ `truncated`. **Không API ghi nào** |
| `lib/features/sheets/services/xlsx_grid_opener.dart` | cổng đĩa duy nhất: **chặn path tương đối** (`ArgumentError`), file thiếu/rỗng ⇒ null |
| `lib/features/sheets/sheets_grid_screen.dart` | màn lưới: cuộn dọc (`ListView` itemExtent ghim) + cuộn ngang (`SingleChildScrollView`), thanh tìm + nút kết quả trước/sau + nhảy tới ô khớp bằng controller (không drag pixel), dòng vị trí hiện `Numbers!B4` + nội dung + `=SUM(B2:B3)`, banner "Chỉ đọc", "Trích bảng thành văn bản" ⇒ clipboard + callback, "Chép ô đang chọn", đổi sheet qua menu, trạng thái "không đọc được"/"bảng trống" |
| `test/great_library/fixtures/b23_xlsx_fixture.dart` | fixture B23 dựng trong code (`ZipEncoder`), có `styles.xml` tối thiểu cho dung hoà như file thật |
| `test/sheets/xlsx_document_test.dart` | test thuần: mở fixture, kích thước lưới, giá trị ô công thức, địa chỉ ô, tìm kiếm, khuôn TAB, biên định dạng (rich run/inline/bool/lỗi/`100.0`/thực thể + `&#10;`/ô vượt trần), zip rác ⇒ null, opener chặn path tương đối |
| `test/sheets/sheets_grid_screen_test.dart` | widget test với fake nguồn (10 case): chọn ô + địa chỉ, tìm nhảy ô (assert offset cuộn > 0 và ô vào viewport), duyệt kết quả, không có kết quả, trích bảng (callback + clipboard đúng khuôn), chép ô, đổi sheet, `scrollUntilVisible`/`ensureVisible`, file không đọc được, bảng trống, locale `en` |
| `test/i18n/sheets_grid_i18n_test.dart` | máy bắt INV-4: quét literal `uiText` trong màn lưới + 4 chuỗi nội suy, đòi đủ **hai** catalog với giá trị khớp nguyên văn |
| `test/great_library/doc_engine_burnin_test.dart` | **B23**: engine mở fixture (`kind=sheets`, 2 trang label `Numbers`/`Notes`, khổ > 0) + assert đường chữ của shim rỗng với workbook (bằng chứng định kỳ cho quyết định R3) + reader Dart đọc ô công thức/kích thước/marker trong text trích bảng |
| `.github/workflows/plan065_tests.yml` | thêm `lib/features/sheets/**` + `test/sheets/**` + `test/i18n/sheets_grid_i18n_test.dart` vào paths; ba file test vào danh sách chạy |
| `tool/legacy_ui_english_overrides.json`, `lib/core/language/generated_legacy_ui_fallbacks.dart` | 15 chuỗi mới, **hai file, khớp nguyên văn**; JSON hợp lệ (4833 khóa); **không chạy generator** (đang hỏng từ trước) |

## 3. Nghiệm thu lát

- **B23** ✅ **đã đo thật trên CI** (run `53198845244`, lane
  `plan065_corpus.yml`, có `IN4UP_DOC_FFI` chỉ `.so` build từ submodule ⇒ test
  chạy chứ không skip): engine mở fixture, `Numbers` = 4 "trang", `Notes` = 1
  "trang", nhãn trang = địa chỉ hàng (`A1…A4`), `page_plain_text` trang 0 chứa
  `100` (giá trị cache của `=SUM(B2:B3)`), marker `IN4UPMARKER` rơi đúng ô `A4`.
  Cùng số với reader Dart ⇒ reader và engine nhìn file như nhau.
- **10 widget case + reader unit + máy bắt i18n** ✅ ở lane hồi quy
  `plan065_tests.yml` — **xanh ở run `53204545509`** (HEAD `9a2a4b8`), kèm
  `in4up_docs package analyze + test` ✅. Widget test dùng fake opener nên chạy
  không cần pack engine; lát này không đụng `packages/in4up_docs`.
- **Hồi quy + corpus xanh kèm run-id**: xem bảng dưới đây.
- **INV**: `packages/in4up_docs/rust/**` và `lib/features/pdf_reader/**`
  (gồm `pdf_geometry.dart`) **không đổi một dòng**; path xuống engine/opener
  đều tuyệt đối; `kDocEngineReadOnlyTools`/`kDocEngineWriteTools` không đổi
  (lát không gọi `execute` nào); i18n đủ hai file; test dưới fold cuộn qua
  `ScrollPosition` thật của Scrollable + `ensureVisible` — **không có drag theo
  số pixel** (INV-5); không sửa `test/cabin/cabin_vocab_bridge_test.dart` dù
  chính test đó làm đỏ wide oracle (mục 5).

## 4. Nợ ghi lại (có chủ đích, không phải sót)

1. **Locator địa chỉ ô**: `EvidenceLocator` chưa có khóa cho `Numbers!B4`
   (S1 — chưa merge trên base này, đang ở `arena/bda09611-in4up` — chỉ thêm
   `kind`). Màn đã bắn `onCellSelected(sheetName, address)`; chỉ thiếu chỗ ghi.
   Cần hub duyệt khóa (vd `cell`) vì chạm schema MVA + round-trip.
2. **Không tính lại công thức**: reader hiển thị cache; file cache hỏng thì
   hiện cache hỏng. Chỉ đường engine (GridCraft `Trust::FromFile`) tính lại.
3. **Định dạng khác**: `.xls/.xlsb/.ods/.csv` chưa đọc (reader chỉ nhận gói
   OOXML `.xlsx`); screen sẽ hiện "không đọc được file bảng tính này.".
4. **R1 — lát shim đề xuất**: thêm `in4up_doc_sheets/sheet_axes/sheet_cells/
   sheet_find` vào `in4up-doc-ffi` (apiVersion 1→2) để (2)(3) hết nợ và lưới
   dùng được giá trị tính lại + `.xls/.ods`. Phạm INV-1 ⇒ cần chủ trương hub,
   không làm tiện tay.
5. **Điểm mở file**: màn chưa được nối vào router/nút mở `.xlsx` — đó là S5
   (kèm hệ quả đã chốt: `.xlsx` mở **không cần** engine pack, nên sheet
   "cần Document Engine" của S5 chỉ đúng cho `.docx`/`.pptx`).
6. **Ngày/giờ + ô gộp**: reader bỏ qua number format ⇒ ô ngày hiện số serial
   (45000…) thay vì `dd/MM/yyyy`; ô gộp (mergeCells) chỉ có giá trị ở ô góc
   trên-trái, lưới không vẽ span. Cần đọc `xl/styles.xml` numFmt (và
   `mergeCells`) khi nào lưới phải "như Excel" — thuộc R1/lát tô màu.
7. **Frozen panes / kiểu dáng**: lưới chưa giữ hàng-cột đóng băng, chưa tô
   màu theo style (reader bỏ qua style có chủ đích).
8. **Merge**: lát này và S3 (`arena/c1d879ef-in4up`) cùng sửa
   `.github/workflows/plan065_tests.yml` (danh sách test + paths),
   `test/great_library/doc_engine_burnin_test.dart` (import + cuối group) và
   hai catalog i18n (đều chèn ở đầu) ⇒ conflict textual dễ, giữ cả hai phía.
   Line B23 đánh số theo kế hoạch (B21/B22 dành cho S2/S3 song song).

## 5. Run-id và kết quả CI (đo trên `arena/c298eada-in4up`)

Lane nghiệm thu lát — `plan065_tests.yml` (ma trận paths + `workflow_dispatch`):

| run | HEAD | kết quả |
|---|---|---|
| `53196371416` | `8a6e4a9` | cancelled — runner kẹt queue, không phải đỏ vì code |
| `53196474313` | `4a19d77` | ✗ — 3 lỗi CI bắt được (mục 6) |
| `53198845245` | `2007eb7` | ✗ — reader hết lỗi, còn assertion `TextEditor` |
| `53202411350` | `344252a` | ✗ — 2 widget case đỏ |
| `53204020705` | `a934cf4` | ✓ success — `plan065-regressions` + `in4up_docs package analyze + test` |
| **`53204545509`** | **`9a2a4b8`** | **✓ success** (HEAD có lưới tô theo token) — **XANH** |

Burn-in B23 với engine THẬT — lane `plan065_corpus.yml`, run
**`53198845244`** (HEAD `2007eb7`): **✓ success**. Bước
`Corpus đối chiếu (engine vs pdfrx)` chạy
`flutter test doc_engine_corpus_test.dart doc_engine_burnin_test.dart` với
`IN4UP_DOC_FFI` chỉ tới `.so` build từ submodule ⇒ B23 THỰC SỰ chạy, không skip.
Đây là phép đo §6.2 của spike: engine mở được fixture, `Numbers` dựng 4 "trang"
(= 4 hàng), `Notes` 1 "trang" (= 2 hàng), nhãn trang `A1…A4` = địa chỉ hàng,
`page_plain_text` trang 0 chứa `100` (giá trị cache của `=SUM(B2:B3)`) và
`IN4UPMARKER` rơi ở ô `A4` — cùng số với reader Dart.

Cổng khác trên HEAD cuối:

| cổng | run | kết quả |
|---|---|---|
| Design guard (`design_lint` + theme tests) | `53206528600` (HEAD) · `53204625826` | ✓ success (trước đó ✗ vì `Colors.blue`, xem mục 6) |
| Deploy Flutter web | `53206528543` (HEAD) · `53204625823` | ✓ success |
| Web preview | `53204625816` | skipped (đúng thiết kế — không phải PR) |
| App Analyze + Locale Test (wide oracle) | `53204545485` | ✗ — nhưng **không phải vì lát này** |

Wide oracle đỏ đúng MỘT test: `test/cabin/cabin_vocab_bridge_test.dart:58`
(`Expected: DateTime 2027-01-01 00:00:00.000` vs `Actual: … 21:58:55`) —
`analyze-and-locale-test` và `vocabulary-form-regressions` cùng chết ở đó.
Đã đối chứng: ba nhánh anh em không có code sheets cũng đỏ y hệt —
`53201165821` (`arena/4b4f0b06-in4up`), `53200893929` (`arena/c1d879ef-in4up`),
`53199650305` (`arena/1f52bd99-in4up`). Nợ sẵn có của repo (test ghim
`DateTime` giữa lúc trời đã sang 2027-01-01), không thuộc phạm vi S4,
không sửa vì nằm ngoài lát.

## 6. Bốn lỗi CI bắt được mà tự soát không ra (bài học, có ghi ở spike)

1. **`ZipEncoder().encode()` trả `List<int>`, không phải `Uint8List`** (archive
   4.x). Hai file test_fail-to-load vì chữ ký. Không có SDK trong sandbox ⇒ chỉ
   CI thấy.
2. **`find.byTooltip` khớp `RawTooltip` chứ không phải `IconButton`** ở flutter
   3.44 ⇒ muốn đọc `onPressed` phải `find.ancestor(of: byTooltip, matching:
   byType(IconButton))`. Tương tự `TextEditor` không tồn tại trong bản material
   exports của bản này.
3. **Chuỗi nội suy bị template chung của catalog nuốt**: `'Đã chép bảng, 3 dòng'`
   khớp khuôn `'{value0} dòng'` ⇒ dịch ra `… 3 lines`, không phải `… 3 rows`.
   Lát sau đổi sang nhãn tĩnh `Đã chép bảng tính vào clipboard.` + chip số
   `3 × 2` (ký hiệu trung lập locale). Máy bắt i18n mới là thứ lộ ra chuyện này;
   nó phải ở lại test suite.
4. **`Colors.blue.shade100` làm đỏ `design_guard`** — ratchet màu của
   `tool/design_lint_baseline.json` (blue: 48 chỗ). Đã đổi lưới sang
   `ColorScheme` + `AppColors.gold`; kèm bài học: `design_lint.py` chạy được
   ngay trong sandbox (chỉ cần python3) ⇒ phải chạy trước khi push; Design guard
   không cần Flutter SDK nên đừng đổ tại thiếu SDK.

## 7. Kết luận lát

S4 đạt nghiệm thu: reader thuần Dart đọc đúng fixture (kể cả ô công thức = giá trị
cache), màn lưới cuộn hàng/cột, tìm kiếm nhảy tới ô, trích bảng một dòng/ô nối
TAB, chỉ-đọc, không FFI, không đường sửa. `plan065_tests.yml` ✓ (`53204545509`) +
burn-in B23 với engine thật ✓ (`53198845244`) + Design guard ✓ (`53204625826`) +
Deploy web ✓ (`53204625823`). Wide oracle chỉ đỏ vì nợ ngày-tháng có sẵn của repo,
đã đối chứng trên ba nhánh anh em. Nợ còn lại ghi ở mục 4 — đáng kể nhất là locator ô (defer theo
quyết định owner) và lát shim R1 để `.docx`/`.pptx` đi cùng đường engine.

**Chưa xong việc của nhánh con:** không tự merge, không sửa README/KANBAN/PLAN
trên nhánh con — owner mở PR từ `arena/c298eada-in4up`.
