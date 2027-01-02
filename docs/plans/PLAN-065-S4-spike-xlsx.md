# PLAN-065 Phase 2 — S4 SPIKE (go/no-go): đọc `.xlsx` từ tầng Dart

> Ngày đo: 2027-01-01. Branch: `arena/c298eada-in4up`, base `662ea87`
> (tip của `arena/97d1779c-in4up` lúc đo: `9d0e913`). Rev engine ghim:
> `third_party/artefact` = `da4a92942a02f5716d566e53705bdc7a9a6b213e`
> (submodule chưa checkout trong sandbox — mọi dòng engine trích dẫn dưới
> đọc nguyên văn tại SHA đó qua GitHub raw, không đoán).
>
> **Kết luận: NO-GO cho đường đọc ô QUA ENGINE.** Không có cách nào từ Dart
> lấy được giá trị ô của một workbook mà không sửa Rust (đụng INV-1) hoặc
> thêm tool ngoài danh sách (đụng INV-3). Spike trượt theo đúng điều khoản
> "trượt thì dừng và báo cáo" ⇒ lát S4 **dừng ở đây, chưa code**. Chi tiết
> số đo + ba lối đi + đề xuất ở cuối.

## 0. Vì sao phải đo trước

S3 (pptx, `arena/c1d879ef-in4up`) đi được bằng đúng khuôn "adapter Dart bọc
shim sẵn có": `open()` → `pagePlainText()` → `renderPage()`, không đụng Rust.
Khuôn đó **lặp lại được với pptx vì slide có lớp chữ thật**. Với workbook,
cả ba hàm đó rỗng hoặc là thumbnail — nên không suy luận từ S3 được, phải đo.

## 1. Fixture B23 dựng trong code — số đo (ĐẠT, dựng được)

Fixture tối thiểu viết bằng zipfile thuần (không cần openpyxl), dựng lại y
hệt bằng `package:archive` trong test được (tiền lệ: B22 dựng `.pptx` bằng
`ZipEncoder` nguyên như vậy).

```
file:            2392 bytes, deflate
phần tử zip:     [Content_Types].xml, _rels/.rels, xl/workbook.xml,
                 xl/_rels/workbook.xml.rels, xl/sharedStrings.xml,
                 xl/worksheets/sheet1.xml, xl/worksheets/sheet2.xml
workbook:        2 sheet — "Numbers", "Notes"

sheet "Numbers"  4 hàng × 3 cột (khớp kỳ vọng)
  A1=Mon hoc     B1=So cau      C1=Ty le
  A2=Markov      B2=40          C2=0.4   <= B2/100   (công thức + cache)
  A3=Cabin       B3=60          C3=0.6   <= B3/100   (công thức + cache)
  A4=IN4UPMARKER B4=100         C4=1     <= SUM(B2:B3) / SUM(C2:C3)

sheet "Notes"    2 hàng × 2 cột
  A1=Ghi chu     B1=Do dai
  A2=IN4UP o A2  B2=10          <= LEN(A2)
```

Ba bài học dựng fixture (đã trả giá trong lúc đo, save cho người sau):

1. `<f>` trong OOXML **không** chứa dấu `=`. Ghi `<f>=SUM(B2:B3)</f>` là
   file hỏng; phải ghi `<f>SUM(B2:B3)</f>`.
2. Ô công thức phải ghi kèm **giá trị cache** `<v>`; nếu chỉ có `<f>` thì
   mọi bộ đọc phía Dart (và cả bảng hiển thị) thấy ô trống.
3. Chuỗi đi qua `xl/sharedStrings.xml` (chỉ số trong `<v>`, `t="s"`), không
   phải nội dung trong `<c>`.

⇒ Điều kiện "fixture có công thức + ô text/số + marker, kích thước lưới kỳ
vọng" **đo được và ĐẠT** ở tầng file.

## 2. Đường engine: ô dữ liệu nằm ở đâu — số đo (TRƯỢT)

### 2.1Dữ liệu ô chỉ tồn tại ở API Rust, không có trong C-ABI của shim

`engine/mobile/src/lib.rs` (rev ghim) — **11** hàm sheet trên `MobileSession`,
tất cả `#[uniffi::export]`, không hàm nào đi qua C-ABI:

```
sheets  sheet_axes  sheet_cells  sheet_find  sheet_input  sheet_stats
sheet_merges  sheet_pictures  sheet_charts  sheet_command  sheet_set_cell
```

`packages/in4up_docs/rust/src/lib.rs` (shim, file trong repo này) export
**21** hàm `in4up_doc_*`: api_version, engine_version, last_error,
free_string, free_buffer, create_session, destroy_session, open, close,
document_info, outline, render_page, file_thumbnail, reading_blocks,
page_plain_text, find_in_page, tools, execute, export_formats,
export_office, save_office. **0 hàm sheet** (grep `sheet` trong shim = 1 lần
duy nhất, nhánh `DocumentKind::Sheets => "sheets"` của hàm map kind).

⇒ `sheet_cells` / `sheet_axes` / `sheet_find` (ba hàm duy nhất cho lưới +
địa chỉ ô + tìm kiếm) **không tới được Dart**. Muốn tới được thì phải thêm
`in4up_doc_sheet_*` vào shim = sửa Rust = cấm (INV-1).

### 2.2 Bảng 155 tool headless không có tool sheet nào

`engine/crates/automation/src/tools.rs` (rev ghim): **155** tool, **49** cái
khai `.ro()`. Tìm theo `sheet|grid|cell|workbook|xls` trong tên tool:
**0 kết quả**. Nghĩa là không tồn tại `execute("sheet_cells", …)` để đi qua
cổng whitelist sẵn có. Tool gần nhất chỉ là đường một chiều PDF→Office
(`doc_export_office`) và Office→**PDF** (`doc_create` `from:"office"`,
"every visible Excel sheet as a grid").

### 2.3 Ba mặt shim đang có đều rỗng/thumbnail với workbook

| Hàm shim | Với `.xlsx` (đọc code rev ghim) | Dùng được gì |
| --- | --- | --- |
| `page_plain_text` | `SheetBook::page_text()` trả `PageText::default()` — comment nguyên văn: "the grid has its own search" | **rỗng**, 0 ký tự |
| `reading_blocks` | cùng nguồn PageText | **rỗng**, 0 block ⇒ đường học (segmenter) không có gì |
| `find_in_page` | cùng nguồn PageText | **rỗng**, 0 kết quả (tìm thật của lưới là `sheet_find`, không export) |
| `render_page` | `SheetBook::render_page()` — comment: "A plain picture of the sheet's top-left: cell fills and grid lines (thumbnails; the app draws the real grid itself)" | chỉ có **mực grey + kẻ ô, không có chữ**; và giới hạn 2048 px |

### 2.4Vì sao tool PDF không với tới workbook

`MobileSession::open()` (rev ghim): nếu `office::file_at()` nhận ra file
Office thì **return sớm**, tài liệu chỉ được cài vào map `office`
(`next_office`), **không** đi qua `doc_open` của Automation. Mọi tool có
tham số `doc` (`text_extract`, `doc_info`, `reading_blocks`…) đánh vào
Automation session ⇒ không thấy doc id của workbook. Đây là lý do B1–B20
(chỉ PDF) đi tool runner trơn tru còn Office thì không.

### 2.5 Cái engine ĐỌC được qua shim hiện tại (thành phần đạt)

Để báo cáo không chỉ toàn lỗi: mở `.xlsx` bằng shim **có** trả về

* `DocInfo.kind = sheets` (nhánh map đã có trong shim),
* `pages` = **mỗi sheet một "trang"**: `label` = tên sheet, `width/height` =
  kích thước vùng dùng tính bằng **point** (`extent()`, tối thiểu 20 hàng ×
  8 cột), `rotation` luôn 0.

⇒ Một burn-in B23 viết **ngay hôm nay, không sửa Rust** chỉ khẳng định được:
mở được fixture, `kind=sheets`, đủ 2 sheet, label đúng tên, khổ > 0.
Nó **không** khẳng định được "giá trị ô công thức đúng kỳ vọng" và "kích
thước lưới" theo nghĩa hàng×cột — hai vò chính của spike.

### 2.6Đường ghi phải chết (đã kiểm)

`MobileSession::sheet_set_cell` (bọc GridCraft `cell.set`) và
`sheet_command` (chạy được `cell.set`, `home.*`, `edit.undo`…) là đường sửa
ô. Shim **không** bind, bindings Dart **không** có symbol nào chứa `sheet`
(grep = 0 ở `document_engine_bindings.dart`, `document_session.dart`).
`kDocEngineWriteTools` giữ nguyên. Không có đường sửa ô nào, và để nguyên.

## 3. Chặn thứ hai: S1 chưa có trong base

`lib/knowledge/models/evidence.dart` ở base (`662ea87`, và cả tip
`arena/97d1779c-in4up` = `9d0e913`) **không có** trục `kind` —
`EvidenceLocator` chỉ có page/rect/offset/url/scroll/timestamp.

S1 thật đang nằm ở `arena/bda09611-in4up` (commit
"feat(plan065): S1 DocumentKind + optional Evidence.locator.kind"), hồi quy
xanh `plan065_tests.yml` run `53191782748`; branch S3 (`arena/c1d879ef-in4up`)
đã mang theo nó (`evidence.dart` +19 dòng: `String? kind` + getter
`docKind => kind ?? 'pdf'`, `toJson` chỉ ghi khi khác null).

⇒ Yêu cầu "locator `kind=sheets` kèm địa chỉ ô" của S4 cần S1 đã merge. Trên
base này, muốn có `kind` thì phải chép lại chính 19 dòng của S1 (trùng việc
lát khác, dễ conflict lúc merge), và **vẫn thiếu một ô cho địa chỉ ô**:
schema locator hiện không có khóa nào chứa "A4"/tên sheet, kể cả sau S1
(S3 chỉ dùng `kind:'slides' + page`).

## 4. Ba lối đi, kèm giá

| Lối | Cách | Rust? | Tool mới? | Được gì | Mất gì |
| --- | --- | --- | --- | --- | --- |
| **R1** shim `in4up_doc_sheet_*` | thêm 3–4 hàm C-ABI (sheets/axes/cells/find) + bindings + model | **CÓ — phạm INV-1** | không | lưới + ô + tìm kiếm "chính chủ engine", GridCraft tự tính lại công thức khi mở (`Trust::FromFile`) | phải chủ trương sửa shim; thêm bề mặt ABI (apiVersion 1→2); phải test đường ghi không lộ ra |
| **R2** vòng qua PDF | `exportOffice(doc,"pdf",temp)` (đã bind, chưa dùng) → `open(pdf)` → `text_extract`/`reading_blocks` | không | **không** — `exportOffice` là hàm file của shim, text đi qua tool `.ro` đã whitelist | chữ vào đường học thật; mỗi dòng một hàng, ô kề nhau nối `tab` đúng như `text_extract` mô tả | không có **địa chỉ ô** ⇒ không "nhảy tới ô" được; phải ghi file dẫn xuất (temp) — cần owner duyệt; phụ thuộc layout PDF của lưới; chưa đo được trong sandbox (không cargo) |
| **R3** adapter xlsx thuần Dart | `package:archive` (app đang dùng `^4.0.9`) đọc zip + XML sheet/sharedStrings | không | không | đúng thứ lát yêu cầu: hàng×cột, **địa chỉ ô A1**, tìm kiếm nhảy ô, trích `tab`-joined; chạy **không cần engine pack** (lưới nhẹ, nhanh); test thuần Dart không cần `.so` | ô công thức = **giá trị cache trong file** (Excel luôn ghi cache) ⇒ file cache hỏng thì đọc hỏng, không tính lại; chỉ `.xlsx` (`.xls/.xlsb/.ods/.csv` vẫn phải chờ engine); thêm dep `archive` vào `packages/in4up_docs` |

## 5. Đề xuất

**R3** cho lát này, và ghi nợ R1 thành một lát shim riêng (đổi INV-1 thành
quyết định có chủ trương, không phải việc tiện tay):

* khớp phạm vi ghi trong prompt ("màn hình lưới + **adapter xlsx** + test");
* không đụng Rust, không nới whitelist, không ghi gì xuống nguồn — INV còn
  nguyên;
* lưới chỉ-đọc + tìm kiếm + địa chỉ ô + trích bảng `tab` làm được đủ, và
  widget test chạy được bằng fake mà không cần thư viện native (điểm R1/R2
  đều không cho).

Hai thứ R3 cần owner/hub chốt hộ vì **đổi kiến trúc đã ghi trong plan**:

1. Lưới Excel đọc **không cần Document Engine** nữa ⇒ câu chuyện S5 ("Cần
   Document Engine ~41 MB để mở nguyên bản") chỉ còn đúng cho .docx/.pptx.
   Nếu muốn nhất quán "Office nào cũng qua pack", phải đi R1 thay vì R3.
2. `Evidence.locator` cần thêm khóa địa chỉ ô (vd `cell: "Numbers!B4"`) —
   nằm ngoài S1 (S1 chỉ thêm `kind`). Nếu chưa duyệt, S4 chỉ hiển thị địa
   chỉ ô trên màn, **chưa** ghi locator, và ghi nợ lại.

## 6. Bằng chứng CI

Chưa có run-id của lát vì **không có commit code**: commit này chỉ chạm
`docs/plans/**`, không nằm trong paths filter của lane nào ⇒ hai lane không
chạy. Trạng thái nền lúc đo:

* `plan065_tests.yml` — success gần nhất trên `arena/97d1779c-in4up`:
  run `53192069028` (workflow_dispatch); S1 xanh: run `53191782748`
  (`arena/bda09611-in4up`); S3 đang chạy: run `53192223395`.
* `plan065_corpus.yml` — success gần nhất `53184851608` (workflow_dispatch,
  `arena/97d1779c-in4up`); của S3 đang chạy: `53192223549`.

## 7. Phụ lục: con số đo nhanh để tái hiện

* shim exports: `grep -c no_mangle packages/in4up_docs/rust/src/lib.rs` → 21
* shim nhắc "sheet": `grep -ci sheet …/lib.rs` → 1 (nhánh map kind)
* Dart bindings/session nhắc "sheet": 0 / 0
* tools.rs: `grep -c '        t("'` → 155; `grep -c '.ro()'` → 49; tên tool
  có `sheet|grid|cell|workbook|xls` → 0
* MobileSession sheet API: `grep -n "pub fn sheet" engine/mobile/src/lib.rs`
  → 11 (danh sách ở §2.1)
* fixture: 2392 bytes / 7 phần tử zip / Numbers 4×3 / Notes 2×2 /
  B4=100, C4=1, C2=0.4, C3=0.6, marker tại A4

## 8. Quyết định của owner (2027-01-01) — chốt đường đi

Chủ sở hữu đọc số đo và chốt hai việc:

1. **Đi R3** — adapter `.xlsx` thuần Dart (`package:archive`, app đã có dep
   `^4.0.9`), không sửa shim, không thêm tool. Hệ quả đã chấp nhận:
   * ô công thức hiển thị **giá trị cache trong file**, không tính lại;
   * lát này chỉ nhận `.xlsx`; `.xls/.xlsb/.ods/.csv` vẫn chờ đường engine
     (R1) — reader Dart không đoán định dạng cũ;
   * lưới Excel **không cần Document Engine** ⇒ câu chuyện "cần pack ~41 MB"
     của S5 chỉ còn đúng cho `.docx`/`.pptx`. Ghi ở §5.
2. **Deferred locator** — KHÔNG thêm khóa địa chỉ ô vào `EvidenceLocator` ở
   lát này. Màn lưới chỉ hiển thị địa chỉ (`Numbers!B4`) và bắn
   `onCellSelected(sheetName, address)` cho tầng trên; việc ghi locator
   `kind=sheets` + ô chờ (a) S1 merge vào base và (b) hub duyệt khóa địa chỉ ô
   cho schema MVA. Ghi nợ trong báo cáo lát.

Lát được thi công theo R3 trên cùng branch (`arena/c298eada-in4up`):
`lib/features/sheets/services/xlsx_document.dart` (reader),
`lib/features/sheets/services/xlsx_grid_opener.dart` (cổng đĩa, chặn path
tương đối), `lib/features/sheets/sheets_grid_screen.dart` (lưới chỉ-đọc),
test `test/sheets/**` + burn-in B23. R1 (thêm `in4up_doc_sheet_*`) được ghi
nợ thành một lát shim riêng, có chủ trương, không làm tiện tay.
