# BÁO CÁO THƯ 42 — `WORD-READ-EXPORT-001`: Đọc Word gần nguyên bản + xuất `.docx`

> CẤP VIỆC: `WORD-READ-EXPORT-001`
> Nhánh: `arena/1d5d257e-in4up` · PR: **#395** · Base: `f6b588f` (tip gate)
> Ngày: 2026-12-24 · Agent: Arena session 1d5d257e
> Điều phối: KHÔNG đụng file của #387 (import), #381/#356 (top bar),
> #388/#363 (floating actions), #384 (main_shell), #358/#356 (text_provider),
> #393 (OCR), #394 (PDF xuất) — đã đối chiếu danh sách file từng PR.

## 1. Tóm tắt cho Owner (đọc trước)

1. **Đã chọn hướng "tự dựng OOXML bằng widget Flutter"** — PoC có thể đo,
   offline 100%, **không thêm dependency** (chỉ dùng `archive` 4.7.1 đã có
   trong pubspec, MIT). Đúng triết lý ADR-0103 (EPUB tự phân tích, không
   WebView) và `TextSourceLoader`. Bảng so sánh 4 hướng ở §3.
2. **Đọc**: 5 file `lib/features/docx_reader/` — mở `.docx` thành khối
   đoạn/bảng/ảnh/header/footer + **2 chế độ chuyển đổi rõ ràng**
   (gần nguyên bản ↔ văn bản thuần hiện hữu cho tra từ/đọc to),
   vị trí đọc theo dấu vân tay md5, lỗi phân lớp rõ ràng (hỏng/đặt mật
   khẩu/`.doc` cũ/quá lớn…). **Wiring mở từ luồng import CHƯA làm** — mọi
   entry tự nhiên đều đang bị PR #387 sửa → bàn giao **HQ-004** (§8).
3. **`.doc` cũ**: khảo sát riêng, **không hỗ trợ, không đổi đuôi giả vờ
   chuyển** — hiện hint "lưu thành `.docx` hoặc `.txt`" (§6).
4. **Xuất**: 3 file `lib/features/docx_export/` — tự viết gói OOXML tối
   thiểu (ZIP + XML), Unicode nguyên vẹn, cấu trúc đoạn/bảng cặp đúng
   dữ liệu, 2 bố cục cặp (trên–dưới / 2 cột), **qua cổng ADR-0029** nên
   tự hủy/không bao giờ ghi đè. Service **không tự gọi** — chỉ UI bấm xuất.
5. **Chưa kiểm (không nói "xong")**: thiết bị thật, APK/RAM tải thực,
   mở file export bằng Word/LibreOffice thật, wiring tab Đọc từ import.
   CI (test tự fixture + đo thời gian parse) là máy bắt duy nhất ở sandbox
   này — không có Flutter SDK local.

## 2. Rà luồng hiện hữu + THƯ-37/#387 + PR mở (trước khi code)

| Hạng mục | Bằng chứng | Hệ quả cho việc này |
|---|---|---|
| Đọc `.docx` hiện hữu | `lib/services/text_source_loader.dart` — ZIP reader tự viết + `docxXmlToPlainText`, hints `legacyDocHint`/`encryptedDocxHint`/`imageOnlyDocxHint` | Tái dùng: `looksLikeOleDoc`/`looksLikeEncryptedOffice`/`looksLikeZip`/`docxToPlainText` (public, KHÔNG sửa file) |
| Mở docx → tab Đọc | `lib/providers/text_provider.dart` ~700–780 | PR **#385/#386** đang sửa → **cấm đụng** |
| Cổng import/Đọc | `incoming_file_*`, `unified_read_import_service`, `library_*`, `recent_file_card`, `quick_library_sheet`, `main.dart`, `empty_state_widget` | PR **#387** đang sửa → **cấm đụng**; wiring = HQ-004 |
| Thanh trên / floating | `read_top_bar.dart` (#381/#356), `floating_text_actions.dart` (#388/#363), `main_shell.dart` (#384) | cấm đụng |
| EPUB mẫu (THƯ-37) | `git show origin/arena/5c22f0e0:lib/features/epub_reader/*` + ADR-0103 | mượn cấu trúc module + triết lý, không sửa nhánh đó |
| Cổng xuất | `lib/core/files/export_destination_service.dart` + `export_destination.dart` — **ADR-0029** | dùng `exportBytes({bytes, desiredFileName, destination, mimeType})`; MIME docx đã có sẵn (`export_destination.dart:553`) |
| Hợp đồng xuất | `docs/contracts/` **không tồn tại** | hợp đồng đặt trong code (`DocxExportDocument`) + báo cáo này |
| Phụ thuộc | `pubspec.yaml`: `archive 4.7.1` (direct), `html`, `file_picker`, `path_provider`, `share_plus`, `crypto` | đủ cho PoC; **không thêm deps** (pubspec gate-owned) |

## 3. So sánh giải pháp hiển thị `.docx` trên Android (offline ưu tiên)

| Tiêu chí (thư yêu cầu) | (A) WebView + mammoth/docx.js | (B) Office online / Collabora / Graph API | (C) LibreOffice-convert → PDF | **(D) Tự dựng OOXML → widget Flutter (CHỌN)** |
|---|---|---|---|---|
| Font | Tốt (CSS) — nhưng lệch font app | Tốt | Rất tốt | **Trung bình–tốt trong phạm vi đã kiểm**: font mặc định app + bold/italic/gạch/superscript/cỡ; font nhúng (fontTable/embedding) **chưa** |
| Phân trang | Trang HTML, lệch trang Word | Gần đúng | Đúng trang | **Flow dọc (không trang cố định)** — "gần nguyên bản trong phạm vi đã kiểm", ghi rõ giới hạn |
| Hình | Có | Có | Có | **Có** (PNG/JPEG/GIF/WMF đọc được qua bytes; EMU → px) |
| Bảng | Có (CSS) | Có | Có | **Có** (lưới twips, gridSpan, viền, cột đều) — lồng bảng chưa |
| Cột | CSS columns chưa chắc | Có | Có | **Chưa** (layout 1 cột) |
| Header/footer | Khó (cắt trang) | Có | Có | **Có** (part đầu của section — đọc 1 section) |
| Tài liệu phức tạp | Rủi ro JS/asset | Tốt | Rất tốt | **Đo bằng fixture 400 đoạn (test CI)** — trần an toàn chặn file độc hại |
| APK | +JS engine/mammoth bundle (đã có webview nhưng phải dựng seam asset) | Không thêm APK nhưng **cần mạng** | Không khả thi trên Android offline | **+0 dependency**; mã nguồn PoC **78.9 KB / 2.364 dòng** (8 file: 5 đọc + 3 xuất) — đo bằng `wc`, APK delta thật phải đo bằng CI build (**chưa kiểm**) |
| RAM | webview + DOM | server-side | soffice | Buffer parse theo trần: file ≤ 80 MB, XML ≤ 64 MB, ảnh ≤ 32 MB/ảnh, ≤ 20.000 mục — **RAM đo trên thiết bị: chưa kiểm** |
| Tốc độ | JS parse | mạng + server | convert | **Đo trong CI**: fixture 400 đoạn phải parse < 5000 ms (stopwatch thật trong `docx_rich_parser_test`) — số đo sẽ nằm ở log CI (**chưa đọc số đến khi CI chạy**) |
| License | mammoth MIT + webview hiện có | **Thương mại/phụ thuộc dịch vụ** → thư cấm tự thêm | LibreOffice MPL (bundle nặng) | **Mã włas repo + `archive` MIT** — không phụ thuộc thương mại |
| Duy trì | seam JS mới, 2 pipeline styling | ngoài offline | ngoài Android | Cùng pattern EPUB/TextSourceLoader — maintainer quen; **đổi shape khi Word đổi OOXML = rủi ro duy trì, ghi rõ** |

**Kết luận PoC**: hướng **(D)** là "giải pháp nhỏ phù hợp" theo thư —
triển khai bước đầu ngay (§4–§5). Hướng (B) bị loại ngay vì bắt mạng;
(C) không chạy offline trên Android; (A) để ngỏ làm phương án nâng cấp
fidelity sau (nếu HUB muốn font nhúng/đa cột — cần duyệt thêm seam).

## 4. Đọc `.docx` — đã làm (bước đầu, theo hướng (D))

5 file, **chưa wire vào luồng import** (xem §8):

| File | Vai trò |
|---|---|
| `lib/features/docx_reader/docx_models.dart` | Mô hình thuần (không Flutter): `DocxIssue` 9 mức, `DocxException` (cố ý KHÔNG giữ tên tệp), `DocxBlock` sealed |
| `lib/features/docx_reader/docx_rich_parser.dart` | Đọc ZIP qua `archive` + quét thẻ OOXML tự viết (paragraph/run/table/gridSpan/drawing/header/footer/numbering/styles); trần an toàn kiểu `EpubLimits` |
| `lib/features/docx_reader/docx_document_view.dart` | Dựng khối bằng widget: đoạn (run inline, heading, list, căn), bảng, ảnh, header/footer mờ |
| `lib/features/docx_reader/docx_open_messages.dart` | Câu lỗi từng loại qua `context.uiText` (i18n quét được) |
| `lib/features/docx_reader/docx_reader_screen.dart` | Màn đọc: 2 chế độ, toggle có chú thích (tooltip i18n), vị trí md5 + SharedPreferences, retry, lifecycle |

- **Chuyển đổi rõ ràng**: nút AppBar đổi "gần nguyên bản" ↔ "văn bản
  thuần"; chế độ thuần dùng đúng pipeline hiện hữu (tra từ/đọc to/selection
  giữ nguyên), không âm thầm thay nội dung gốc.
- **Vị trí mở lại**: md5 nội dung → `docx_reader.positions.v1`, cắt 200
  bản nhớ; đổi tên tệp vẫn về đúng chỗ (đúng luật "giữ reopen position").
- **Chữ người dùng = nội dung** → `material.Text` gốc (không qua shim
  dịch), cùng luật sách EPUB; chrome (nút/tiêu đề) dùng `context.uiText`.
- **Mở bằng ứng dụng ngoài**: **CHƯA làm** — cần seam FileProvider/intent
  (manifest = cổng build), không với tay trong PoC. Ghi vào §9.

## 5. Đối chiếu từng tiêu chí hiển thị (trong phạm vi đã kiểm)

| Tiêu chí | Trạng thái | Bằng chứng |
|---|---|---|
| Font | Phạm vi: font app + bold/italic/gạch/sup/sub/cỡ | `docx_document_view._spanFor`; cỡ Word 9pt vẫn hiển thị ≥ 11 (luật CI) |
| Phân trang | **Flow dọc, không trang cố định** — giới hạn có chủ đích | `ListView.builder` |
| Hình | Có (EMU→px, ảnh hỏng không sập) | fixture ảnh PNG thật trong test |
| Bảng | Có: lưới twips, gridSpan, ô thiếu bù, viền | fixture bảng 2×2 |
| Cột | Chưa | — |
| Header/footer | Có (section đầu) | fixture header/footer qua rels |
| Tài liệu phức tạp | Fixture 400 đoạn + 5 loại file hỏng | `docx_rich_parser_test` (CI) |
| Đối chiếu Word thật | **CHƯA KIỂM** — sandbox không có Word/LibreOffice | ghi "chưa kiểm", QA thiết bị ghi riêng |

## 6. `.doc` cũ (Word 97–2003) — khảo sát riêng

- Nhận diện OLE Compound (`D0 CF 11 E0`) tái dùng `looksLikeOleDoc`;
  phân biệt "đặt mật khẩu" (`EncryptedPackage`) vs ".doc thường".
- **Không hỗ trợ đọc, KHÔNG đổi đuôi, KHÔNG giả vờ chuyển** — hint hiện
  hữu: *"Định dạng .doc cũ (Word 97–2003) chưa hỗ trợ — lưu thành .docx
  hoặc .txt"* (đã thêm English trong catalog overrides).
- Đề xuất cho HUB: mở ngoài bằng app của hệ thống (khi có seam §4) hoặc
  để người dùng lưu lại dạng `.docx` — **không** hứa tương đương.

## 7. Xuất `.docx` — đã làm

3 file `lib/features/docx_export/`:

| Thành phần | Chi tiết |
|---|---|
| `docx_export_document.dart` | Hợp đồng: `DocxExportDocument/Paragraph/Run/Table/Pair` + `buildPairBlocks(layout: stacked \| twoColumns)` — tái dùng cho mọi lane có cặp gốc–dịch |
| `docx_writer.dart` | Tự viết ZIP OOXML (4–5 part, `sectPr` A4) — **Unicode nguyên vẹn**, escape XML từng rune (`&<>"'`), `<w:br/>` ↔ `\n`, heading → `pStyle HeadingN` + `outlineLvl`, bảng viền + twips |
| `docx_export_service.dart` | `exportDocument(doc, fileName, destination)` → **`ExportDestinationService.exportBytes`** (cổng ADR-0029): ghi `.part` → rename, trùng tên tự thêm ` (2)` — **không bao giờ ghi đè**, hủy chọn đích ném ngoại lệ cho UI, MIME `…wordprocessingml.document` |

- **Không tự tạo bản dịch**: pair chỉ dựng từ dữ liệu đã có
  (`DocxExportPair(original, translation)`); stacked = gốc đậm + dịch;
  twoColumns = bảng 3 hàng (nhãn + từng cặp).
- **Không gửi mạng**: service chỉ ghi đĩa qua cổng.
- **Không ghi đè nguồn**: nguồn do người dùng chọn lúc import; file xuất
  là tệp mới qua cổng.
- **Phối hợp THƯ-41**: hợp đồng đặt trong code (không có `docs/contracts/`
  để chép) — nêu trong §9 để HUB quyết nơi đặt hợp đồng chính thức.
- **Chưa kiểm**: mở bằng Word/LibreOffice thật (sandbox không có) — máy
  bắt hiện tại = round-trip tự đọc lại (`docx_writer_test`) + cấu trúc
  package. Số liệu "số liệu đúng" của nghiệm thu: test đếm paragraph/
  hàng ô khớp dữ liệu đầu vào.

## 8. Wiring mở `.docx` từ tab Đọc — ĐÃ NỐI (HUB yêu cầu 25/12)

HUB yêu cầu nối thật, không để bàn giao treo. Đã làm theo hướng **ít chạm
nhất** để không đè cổng EPUB (#387 đang mở, sửa đúng các file của cổng import):

| Chỗ nối | File | Vì sao ở đây |
|---|---|---|
| Điểm nối thuần (nhận diện `.docx`, magic ZIP/OLE, route) | **mới** `lib/features/docx_reader/docx_open_seam.dart` | Không `BuildContext`, unit test được; EPUB và Word không biết nhau |
| Nhánh import trong cổng | `lib/screens/read_mode/services/unified_read_import_service.dart` (**1 khối** trước nhánh PDF) | Cửa vào thật của tab Đọc (FilePicker → persist → mở) |
| Cờ "nguồn đang là .docx" | `lib/providers/text_provider.dart` (1 field + 3 dòng) | Đặt sau khi nạp chữ thuần — **không đổi pipeline** tra từ/TTS |
| Lối "Xem gần nguyên bản" ở tab Đọc | `lib/screens/read_mode/read_mode_screen.dart` (1 khối UI) | Mọi cửa vào khác (thư viện, tệp gần đây, quick sheet) đều tới được bố cục mà **không phải sửa file của #387** |

Luồng chạy: chọn `.docx` → cổng sao tệp vào bộ nhớ app → `TextProvider`
nạp **chữ thuần** (tra từ/đọc to/vị trí như cũ) → đẩy `DocxReaderScreen`
(bố cục gần nguyên bản) lên. Trong màn đọc có nút chuyển "Văn bản thuần" ↔
"Xem gần nguyên bản"; ở tab Đọc còn nút cùng tên khi nguồn là Word.

`.doc` cũ KHÔNG đi vào nhánh này (seam chỉ nhận `.docx`) ⇒ vẫn nhận đúng
hint "lưu thành .docx/.txt", không đổi đuôi giả vờ chuyển định dạng.

Bàn giao cũ giữ nguyên để #387 biết seam: `docs/handoff/HQ-004-word-docx-open-wiring.md`.

## 9. Đối chiếu nghiệm thu

| Mục nghiệm thu | Trạng thái | Ghi chú |
|---|---|---|
| Fixture tự tạo: `.docx` tiếng Việt, bảng, ảnh, header/footer, tài liệu phức tạp | **Đạt (CI)** | `test/docx_reader/docx_fixture.dart` — tự dựng binary, không tải mạng |
| Font thiếu | **Phạm vi** — không nhúng font; font app thay thế | §5 |
| File hỏng, đặt mật khẩu, lớn, `.doc` cũ | **Đạt (CI)** | corrupt zip / OLE thường / OLE EncryptedPackage / vượt trần 80 MB |
| Tệp không có quyền / thiếu | **Đạt (CI logic)** — `missing` → câu lỗi | thiết bị thật: chưa kiểm |
| Đối chiếu Word tham chiếu bằng ảnh/trang | **CHƯA KIỂM** | sandbox không có Word — QA thiết bị ghi riêng |
| Chọn/mở `.docx` từ tab Đọc → màn đọc | **Đạt (CI)** | `docx_open_flow_test.dart` — seam + màn đọc thật trên tệp thật |
| Mở lại/vị trí đọc | **Code + test fixture** · **CHƯA KIỂM thiết bị thật** | lưu theo md5 nội dung; QA ghi riêng |
| Chọn text/tra từ/TTS chế độ text | **Đạt (CI logic)** — vẫn đúng pipeline cũ | chưa có đo trên thiết bị |
| Không phá PDF/EPUB/intent | **KHÔNG ĐỤNG file của lane khác** (§ header) | |
| Export mở bằng Word/LibreOffice thật | **CHƯA KIỂM** | round-trip tự kiểm + package structure đã có |
| Unicode, cấu trúc/cặp, không mất đoạn | **Đạt (CI)** | `docx_writer_test` — round-trip + escape + đếm |
| Hủy/thiếu đĩa không ghi đè | **Đạt (CI)** | `docx_open_flow_test` — xuất 2 lần thành ` (2)`, tệp đầu nguyên byte, không còn `.part`, nguồn không bị sửa |
| Đo kích thước/hiệu năng | **Mã nguồn 78.9 KB/2.364 dòng lib** (đo `wc`, 8 file); parse < 5 s cho 400 đoạn (test CI); **APK/RAM thiết bị: chưa kiểm** | |
| CI đúng SHA | sau khi push | |
| License | `archive` MIT + mã repo — **không phụ thuộc thương mại** | |

## 10. Phần cần duyệt / còn mở (KHÔNG tự làm)

1. ~~Wiring import~~ — **đã nối** (§8). Còn lại: hợp nhất với nhánh #387 khi
   land (hai khối nằm cạnh nhau trong `unified_read_import_service.dart`).
2. **i18n 8 locale — chặn bởi cổng, có bằng chứng**: 13 chuỗi mới đã có
   English trong `tool/legacy_ui_english_overrides.json`, nhưng **runtime chỉ
   đọc `generated_legacy_ui_fallbacks.dart`** (file do cổng sinh). Chạy
   `python3 tool/generate_legacy_ui_fallbacks.py`:
   * trên nhánh này: `ValueError: 1081 reviewed overrides no longer match … vượt sàn 1068`
   * **trên hub base `4d05512` (không có commit nào của tôi): y hệt 1081/1068**
     ⇒ lỗi có sẵn, không do THƯ-42. Luật repo: **không được nâng sàn**
     (`legacy_ui_stale_baseline.json`) ⇒ phải để cổng/owner dọn.
   * Hệ quả đã biết, không giấu: ở locale ≠ vi, 13 chuỗi mới hiện **nguyên
     văn tiếng Việt** (không sai nghĩa, chưa dịch) cho tới khi cổng regen.
   * Đề nghị cổng làm: regen fallbacks + pack key 8 locale + 13 dòng ARB
     (`docx_*`), hoặc giao owner duyệt bản dịch.
3. **Mở bằng ứng dụng ngoài** — cần FileProvider/intent (cổng build).
4. **Đo thiết bị thật**: APK delta, RAM, tốc độ mở file, screenshot đối
   chiếu Word — chưa kiểm.
5. **Nới fidelity** (font nhúng, đa cột, lồng bảng, đa section): cần HUB
   chọn — PoC hiện tại ghi rõ giới hạn.
6. **Parse chuyển isolate** cho file lớn (hiện đồng bộ, trần 80 MB).
7. **Nơi đặt hợp đồng xuất** chính thức (`docs/contracts/` chưa có).

## 11. Phân biệt bằng chứng / suy luận

- **Bằng chứng**: số dòng/kích thước file (`wc`), danh sách file PR đã
  đối chiếu bằng `gh pr view --json files`, test fixture tự dựng, code
  cổng xuất đọc trực tiếp, `refresh_readme_stats --check` sau khi cập
  README.
- **Suy luận**: số đo APK/RAM/tốc độ trên thiết bị (chưa có), hành vi
  Word thật với file xuất (chưa mở), độ bền khi OOXML đổi (rủi ro nhận
  thức từ cấu trúc định dạng).

## 12. Phản hồi HUB (bình luận PR #395, 25/12) — đối chiếu từng yêu cầu

| HUB yêu cầu | Đã làm | Bằng chứng |
|---|---|---|
| Nối đường chọn/mở `.docx` từ tab Đọc, không đè cổng EPUB | **Xong** — 1 tệp mới (seam) + 1 khối trong cổng import + cờ ở provider + 1 khối UI | §8; `gh pr view --json files` (không đụng file EPUB nào) |
| Test hành vi production từ import tới màn đọc | **Xong** — seam + màn đọc thật, tệp thật trong thư mục tạm | `test/docx_reader/docx_open_flow_test.dart` |
| Xử lý tệp hỏng / mật khẩu / quá lớn | **Xong** — hỏng & mật khẩu kiểm ở màn đọc (đúng câu chữ); quá lớn kiểm ở parser (trần 80 MB) | widget test 3 ca + `docx_rich_parser_test` |
| Bảo vệ nguồn, không tự ghi đè | **Xong** — xuất 2 lần ` (2)`, tệp đầu nguyên byte, nguồn không đổi | export-gate test |
| Hoàn thiện i18n theo quy trình cổng | **Chặn bởi cổng** — script regen đỏ **y hệt trên hub base**; không nâng sàn | §10 mục 2 (có log 2 nơi) |
| Phân biệt rõ bố cục gần nguyên bản có giới hạn | Có: toggle 2 chế độ, nhãn "Xem gần nguyên bản"/"Xem văn bản thuần", §5 liệt kê giới hạn | §5, §10 mục 5 |
| `.doc` cũ chưa hỗ trợ, không đổi đuôi giả | Giữ nguyên — seam loại `.doc`, hint "lưu thành .docx/.txt" | §6 |
| Kiểm tương thích Word/LibreOffice; nếu chưa có thì ghi **chưa kiểm** | **CHƯA KIỂM** — sandbox không có Word/LibreOffice; **không** lấy round-trip tự kiểm làm bằng chứng tương thích | §11 |
| Báo SHA cuối, CI, test thực chạy, giới hạn, phần chưa kiểm | Thân PR #395 (mục Trạng thái CI) + tệp này | — |

### 12.1 Sự cố CI tự gây và cách sửa (ghi để không lặp)

Lần chạy đầu của test luồng làm **job `analyze-and-locale-test` bị kill ở
mốc 25 phút** (`The job has exceeded the maximum execution time of 25m0s`,
run `51775390654`) — không phải repo chậm: job cùng loại ở head trước chỉ
mất ~10 phút. Nguyên nhân: widget test dùng `pumpAndSettle` trên màn đang
hiện `CircularProgressIndicator` (animation vô hạn) trong khi `dart:io`
không chạy dưới đồng hồ giả ⇒ treo tới hạn. Cách sửa: ghi fixture trong
`setUp` (async thật), body test chỉ `tester.runAsync` + `pump` có số nhịp,
mỗi test có `Timeout(Duration(minutes: 2))` để hỏng thì **fail nhanh**.
| Không tự merge/release | Không merge, không release, không force-push | — |

## 13. Gia cố trần giải nén ZIP (HUB rà 25/12 — lỗ hổng thật, đã sửa)

### 13.1 HUB bắt đúng chỗ nào
Trần cũ được kiểm **sau** khi đã giải nén:
`ZipDecoder().decodeBytes(bytes)` → `f.content` → `utf8.decode(...)` rồi mới so
`mainXml.codeUnits.length`. Các phần phụ (`styles`, `numbering`, `rels`,
header/footer) đọc qua `_readOptional`/`_readPart` **không có trần nào trước khi
giải nén**. Cuối `parse` còn gọi `TextSourceLoader.docxToPlainText(bytes)` —
đường **giải nén thứ hai** trên cùng tệp. Và `_importDocx` gọi
`TextProvider.loadTextFile` → `TextSourceLoader.docxToPlainText` → đường **thứ
ba**. Ba đường này đều có thể phình bộ nhớ trước khi kịp từ chối.

### 13.2 Đã sửa bằng gì
| Lớp | File | Cơ chế |
|---|---|---|
| Soi bảng mục lục ZIP **trước khi giải nén** | **mới** `lib/core/files/zip_safety_guard.dart` | Đọc End of Central Directory + Central Directory: số mục, kích thước nén/khai báo từng mục, tổng, tỉ lệ nén. **Không giải nén byte nào**, không cấp phát theo số khai báo |
| Giải nén **có trần cứng** (chặn giữa dòng) | cùng tệp — `ZipSafetyGuard.cappedInflate` | `ZLibDecoder(...).startChunkedConversion` vào sink có trần: chạm trần là ném và dừng, bỏ dữ liệu đã nhận |
| Parser | `docx_rich_parser.dart` | Gọi guard **trước** `ZipDecoder`; từ chối bằng `DocxIssue.tooLarge` (bảng mục lục hỏng → `corrupt`) |
| Đường văn bản thuần | `text_source_loader.dart` (`docxToPlainText`) | Cùng guard + `cappedInflate` cho mọi lần inflate ⇒ `TextProvider.loadTextFile` (đường thứ ba của `_importDocx`) cũng bị chặn |
| Bỏ lần giải nén thứ hai trong `parse` | `docx_rich_parser.dart` | `plainText` dựng từ `docxXmlToPlainText(mainXml)` — hàm chuỗi thuần, **không chạm ZIP** (trước đây mở ZIP lần nữa) |
| Ảnh | `docx_rich_parser.dart` | Kiểm `f.size` khai báo **trước** khi lấy `f.content`; trần số ảnh `maxImages = 2000` |

### 13.3 Trần thực tế (đây là con số, không phải "an toàn" chung chung)
| Trần | Giá trị | Ghi chú |
|---|---|---|
| Tệp trên đĩa (đã nén) | 80 MiB | `maxFileBytes` |
| Số mục trong gói | 20.000 | `maxEntries` |
| Một phần sau giải nén | 64 MiB | `maxPartUncompressedBytes` / `maxDocumentXmlBytes` |
| Tổng sau giải nén (mọi phần) | 128 MiB | `maxTotalUncompressedBytes` |
| Tỉ lệ nén một mục | 200× | bom ZIP thường ≥ 1000× |
| Tỉ lệ nén cả gói | 100× | |
| Một ảnh | 32 MiB | |
| Số ảnh | 2.000 | |
| Trần cứng khi inflate | 64 MiB/phần | áp dụng cả khi số khai báo bị giả mạo |

### 13.4 Bằng chứng (CI)
`test/docx_reader/docx_zip_safety_test.dart`:
- Gói bình thường → `ok` (không chặn nhầm), vẫn đọc ra chữ ở **cả** đường parser và đường `TextSourceLoader`.
- **Kích thước giả mạo 1 GiB** trong Central Directory → `tooLarge` ngay; `parse` ném `tooLarge` trong **< 1,5 s** (nếu có giải nén 1 GiB thì phép đo này không thể đạt) ⇒ chứng minh từ chối **trước khi cấp phát**.
- Phần phụ khai báo 100 MiB (`word/styles.xml`) → `tooLarge`.
- Khai báo 20.001 mục trong EOCD → `tooLarge`.
- **Bom nén thật** (8 MiB chữ lặp, gói trên đĩa < 200 KB, tỉ lệ ~1000×) → bị chặn ở guard; `TextSourceLoader.docxToPlainText` trả `null`.
- Màn đọc mở tệp bom → hiện **"Tệp Word quá lớn để mở an toàn."**, không trắng màn hình, không treo (widget test có `Timeout(2')`).

### 13.5 Giới hạn của cách sửa này (không tuyên bố quá)
- Kích thước khai báo **có thể bị giả mạo**: nếu kẻ xấu khai nhỏ mà dữ liệu thật lớn, guard không thấy — nhưng lần giải nén vẫn đi qua `cappedInflate` (trần cứng 64 MiB/phần) nên **không phình quá trần**, chỉ bị từ chối.
- **ZIP64** (kích thước > 4 GiB) và ZIP streaming không có Central Directory → guard trả `unverified`; `.docx` thật trong phạm vi app không dùng hai dạng này, và bộ giải nén vẫn bị chặn cứng.
- Trần là hằng số trong mã; chưa có cấu hình theo thiết bị (máy RAM thấp vẫn có thể chậm với tài liệu 60–80 MiB dù không vượt trần).
- **Chưa đo RAM thật trên Android** cho các ca này (sandbox không có thiết bị): bằng chứng hiện có là *từ chối trước khi cấp phát* + thời gian chạy, không phải số đo RSS.

## 14. HUB rà lại 26/12 — trần phải nằm TRONG lúc inflate, không chỉ ở bảng mục lục

### 14.1 HUB bắt đúng điều gì
§13 mới chặn ở **khai báo**. Nơi đọc vẫn là `ZipDecoder().decodeBytes(bytes)` rồi `f.content`
(`docx_rich_parser.dart` ~dòng 151 và ~679 cho ảnh). So `f.size` (khai báo) trước và `content.length`
sau khi truy cập **không** chứng minh có trần trong lúc giải nén: nếu metadata bị **giả nhỏ**, khai báo
nằm trong mọi trần nên `inspect` nói `ok`, và dữ liệu thật vẫn được giải nén.

### 14.2 Hành vi thật của `archive` 4.7.1 (bản đang pin — đã đọc mã nguồn, không đoán)
| Câu hỏi của HUB | Trả lời kiểm chứng |
|---|---|
| `decodeBytes` có giải nén eager? | **Không.** `ZipDecoder._decode` chỉ tạo `ArchiveFile` giữ `_rawContent`; inflate xảy ra khi đọc `.content` (`ArchiveFile.readBytes` → `ZipFile.getStream`) |
| Vậy `.content` có trần không? | **Trần của nó CHÍNH LÀ con số khai báo**: `_outputLimit => uncompressedSize`, truyền làm `maxOutputSize` của `ZLibDecoder`, rồi `_checkSize` so bằng đúng khai báo ⇒ vẫn tin metadata, đúng thứ có thể bị giả nhỏ |
| Khi hỏng thì báo lỗi hay im? | `decodeBytes` mặc định `verify: false, throwOnError: false` ⇒ `guardDecode` **nuốt** `ArchiveException` và trả nội dung **rỗng**: hỏng âm thầm, **không** fail-closed |
| Có cấp phát theo khai báo? | Có: `zipDecodeBufferSize(...)` cấp đệm trước tới `min(khai báo, nén×1032, 500 MB)` |

⇒ Kết luận: không thể dựa vào `ArchiveFile.content` để có trần "thật". Đã **bỏ hẳn** đường này cho `.docx`.

### 14.3 Đã thay bằng gì
| Lớp | File | Cơ chế |
|---|---|---|
| **Bộ đọc mục ZIP có trần** | `lib/core/files/zip_safety_guard.dart` — mới `ZipCappedReader` / `ZipEntryRef` / `ZipReadResult` | Tự đọc EOCD + Central Directory → tự tìm local header → cắt vùng dữ liệu nén → inflate vào sink **có trần của mình** (`cappedInflateChecked`) |
| Trần hiệu dụng | cùng tệp | `min(trần nơi gọi, kích thước khai báo, ngân sách tổng còn lại)`: mục khai 1 KiB mà dữ liệu 8 MiB bị cắt ở ~1 KiB ⇒ **không thể** cấp phát theo dữ liệu thật |
| Đối chiếu khai báo | cùng tệp | Độ dài giải nén ≠ khai báo ⇒ `corrupt` (fail-closed). Lưu thô: `compSize ≠ declared` cũng `corrupt` |
| Fail-closed | cùng tệp | Mục **mã hoá** → `corrupt`; phương thức nén lạ (bzip2/lzma/zstd) → `unsupported`; local header sai chữ ký/vượt tệp → `corrupt`; **không** trả byte nào |
| Parser bố cục | `docx_rich_parser.dart` | Bỏ `ZipDecoder`/`ArchiveFile.content`. Mọi phần XML qua `reader.read(name, maxBytes: maxDocumentXmlBytes)`; `tooLarge` ⇒ `DocxException(tooLarge)` |
| Ảnh | `docx_rich_parser.dart` | `reader.read(path, maxBytes: maxImageBytes)` — trần 32 MiB áp **trong** inflate; ảnh vượt trần bị bỏ, tài liệu vẫn đọc được |
| Đường văn bản thuần | `text_source_loader.dart` | `_extractMainDocxXml` dùng `ZipCappedReader` khi có bảng mục lục; quét local header chỉ còn là dự phòng cho ZIP tối giản, và vẫn đi qua `cappedInflate` |

### 14.4 Bằng chứng mới — "khai nhỏ, dữ liệu lớn" (fixture ở cả Central Directory **và** local header)
| Fixture | `ZipSafetyGuard.inspect` | `ZipCappedReader.read` | Parser / Loader |
|---|---|---|---|
| `lyingSizeDocx()` — `word/document.xml` khai **1 KiB**, giải nén **8 MiB** | `ok` (chứng minh soi khai báo **không đủ**) | `tooLarge`, `producedBytes ≤ 1 KiB + 64 KiB`, `bytes` rỗng | `DocxRichParser.parse` → `DocxIssue.tooLarge`, **< 1,5 s**; `docxToPlainText` → `null` |
| `lyingSizeImageDocx()` — ảnh khai **512 B**, giải nén **4 MiB** | `ok` | `tooLarge`, `producedBytes ≤ 512 + 64 KiB` | parse **thành công**, `imageCount == 0`, chữ "Trước ảnh"/"Sau ảnh" vẫn còn |
| `fakeDeclaredSizeDocx()` — khai **1 GiB** | `tooLarge` | `tooLarge` với `producedBytes == 0` (chưa inflate byte nào) | `parse` → `tooLarge` |
| gói thường `vietnameseRichDocx()` | `ok` | `ok`, `producedBytes == bytes.length` | vẫn đọc ra chữ (không chặn nhầm) |

Bằng chứng định lượng cho "không cấp phát quá trần" là **`producedBytes`** — số byte bộ giải nén đã sinh
ra — chứ không chỉ là đo thời gian: sink chỉ giữ tối đa trần, chạm trần là ném **giữa dòng**.

### 14.5 Giới hạn còn lại (vẫn không tuyên bố quá)
- CRC32 **không** được kiểm trong bộ đọc mới (đối chiếu độ dài + cấu trúc thay thế). Tệp hỏng bit vẫn có
  thể đọc ra nội dung sai — nhưng **không** phình bộ nhớ.
- ZIP64 / ZIP không có Central Directory → `ZipCappedReader.open` trả `null`; parser coi là `corrupt`,
  loader rơi về đường quét local header (vẫn có trần khi inflate). `.docx` thật không dùng dạng này.
- Metadata giả **lớn hơn** thật (khai 1 GiB, dữ liệu 1 KiB) bị từ chối hơi chặt — chấp nhận được: fail-closed.
- **Chưa đo RSS** trên Android/máy thật; **chưa mở tệp xuất bằng Word/LibreOffice**. QA Android chưa kiểm.
## 15. HUB rà lại 27/12 — trần BYTE không phải trần RAM (ảnh) và đường dự phòng phải fail-closed

### 15.1 HUB bắt đúng hai điểm
1. `docx_document_view.dart` đưa `Image.memory` **bytes gốc** cho Flutter; trần 32 MiB là kích thước tệp,
   không phải số pixel. PNG 60000×60000 chỉ ~40 byte header vẫn qua trần byte ⇒ decode ≈ 14 GB RAM.
2. `TextSourceLoader._extractMainDocxXml` rơi về quét local header khi `ZipCappedReader.open` trả `null`
   — kể cả khi **có** mục lục nhưng hỏng/ZIP64 ⇒ nguy cơ coi là "ZIP streaming hợp lệ".

### 15.2 Đã sửa
| Điểm | File | Cơ chế |
|---|---|---|
| Đọc kích thước **pixel từ header** trước khi decode | **mới** `lib/core/files/image_safety.dart` — `ImageProbe` | PNG (IHDR), JPEG (SOFn), GIF, BMP, WebP (VP8X/VP8/VP8L). Không decode, không cấp phát theo ảnh |
| Trần pixel | cùng tệp — `ImageSafetyLimits` / `ImagePixelBudget` | 16 triệu pixel/ảnh (≈ 64 MB nếu decode full) · 64 triệu pixel **cộng dồn cả tài liệu** · 32 MiB/ảnh (giữ nguyên) |
| Fail-closed ảnh | cùng tệp | Header không đọc được (định dạng lạ/hỏng) ⇒ `unknownFormat` ⇒ **loại ảnh**, không đoán |
| Parser | `docx_rich_parser.dart` | Ảnh đi qua `imageBudget.accept(bytes)` **trước** khi tạo `DocxImage`; lưu `pixelWidth/pixelHeight` |
| Giảm RAM lúc decode | `docx_document_view.dart` | `cacheWidth`/`cacheHeight` = số pixel **hiển thị** (× devicePixelRatio) ⇒ Flutter decode xuống cỡ vẽ, không giữ bitmap gốc |
| Cảnh báo thay vì im lặng | `docx_rich_parser.dart` + `docx_reader_screen.dart` | `DocxDocument.warnings`: ảnh quá pixel/không đọc được header, phần phụ quá trần/bị bỏ, đủ trần 2000 ảnh- Màn đọc hiện băng "Một phần nội dung … bỏ qua để mở an toàn." + `debugPrint` chi tiết |
| Mục lục có mà không đọc được | `text_source_loader.dart` | Có EOCD mà `ZipCappedReader.open == null` (ZIP64/mục lục hỏng) ⇒ **từ chối**, KHÔNG rơi xuống quét local header |
| Đường dự phòng streaming | cùng tệp | Chỉ dùng khi **không có** EOCD; trần inflate = `min(64 MiB, khai báo)` và đối chiếu `độ dài giải nén == khai báo`, lệch ⇒ `null` |

### 15.3 Bằng chứng (test mới trong `docx_zip_safety_test.dart`)
| Ca | Kỳ vọng |
|---|---|
| `ImageProbe` với PNG/JPEG/GIF/BMP/WebP | đọc đúng rộng×cao; rác ⇒ `null` (không đoán) |
| `pngHeaderOnly(60000, 60000)` (< 200 byte) | `tooManyPixels`, 3,6 tỉ pixel, `acceptedCount == 0` |
| `hugePixelImageDocx()` qua parser | `imageCount == 0`, **có** cảnh báo `tooManyPixels`, chữ "Trước ảnh"/"Sau ảnh" vẫn còn |
| `tinyPixelImageDocx()` (PNG 1×1) | `imageCount == 1`, `pixelWidth/pixelHeight == 1`, **không** cảnh báo (không chặn nhầm) |
| Ngân sách cộng dồn | ảnh thứ hai vượt trần tài liệu ⇒ `documentBudgetExceeded`, `usedPixels` chỉ tính ảnh đã nhận |
| Màn đọc mở `hugePixelImageDocx` | hiện băng cảnh báo, vẫn dựng `DocxDocumentView`, không văng/không trắng màn |
| `streamingDocx()` (bỏ CD+EOCD) | `inspect` = `unverified`, `ZipCappedReader.open == null`, **dự phòng vẫn đọc ra chữ** |
| `streamingLyingSizeDocx()` (khai 1 KiB/8 MiB) | `docxToPlainText == null` — cắt ngay ở 1 KiB, không cấp phát 8 MiB |
| `zip64Docx()` | `docxToPlainText == null`, `parse` ném `DocxException` |
| `encryptedEntryDocx()` | reader `corrupt`, `bytes` rỗng; loader `null`; parser ném |

### 15.4 Giới hạn còn lại (không tuyên bố quá)
- Trần pixel là **hằng số** (16 MP/ảnh, 64 MP/tài liệu); chưa cấu hình theo RAM thiết bị.
- `ImageProbe` chỉ nhận 5 định dạng phổ biến; EMF/WMF/TIFF trong `.docx` bị **loại** (fail-closed) —
  đúng ý "không đoán", nhưng nghĩa là tài liệu dùng các định dạng đó sẽ mất ảnh đó.
- `cacheWidth` giảm RAM decode, **không** thay đổi độ nét khi phóng to ảnh.
- **Chưa đo RSS thật trên Android**; **chưa mở tệp xuất bằng Word/LibreOffice**; QA Android chưa kiểm.
## 16. HUB 02/01/2027 — tạm dừng nhập bộ đọc DOCX riêng; PoC chuyển thành cờ TẮT mặc định

### 16.1 Chỉ đạo và cách thực hiện
| Chỉ đạo | Thực hiện |
|---|---|
| Tạm dừng quyết định nhập bộ đọc riêng | Thêm cờ build `DOCX_LAYOUT_POC` (**mặc định `false`**) trong `lib/features/docx_reader/docx_layout_settings.dart`; quyết định nằm ở **một hàm thuần** `DocxOpenSeam.shouldOpenLayoutReader()` |
| Artefact là ứng viên chính cho xem sát bố cục khi đã cài gói | Chưa nối (repo không có gói này) — đã lập khung so sánh + cột "chờ đo": `docs/Bangiao/THU-42-SO-SANH-BACKEND-DOCX.md`. Cần HUB cho tên gói/phiên bản/cách cài trước khi nối |
| Giữ & rà phần xuất `.docx` nội dung học | **Không đụng** đường xuất; test xuất qua cổng lưu vẫn chạy trong CI (`docx_open_flow_test.dart`) và **không phụ thuộc cờ** |
| Không bỏ PoC, giữ làm dự phòng/so sánh | Mã + test giữ nguyên 100%; chỉ đổi **mặc định**. Bật bằng `--dart-define=DOCX_LAYOUT_POC=true` |
| Chưa nhập nguyên trình đọc thứ hai | Cờ TẮT ⇒ `.docx` ở tab Đọc đi **đường văn bản cũ** (tra từ/đọc to/chọn câu như trước THƯ-42), không dựng màn đọc thứ hai |
| Chọn phương án **sau khi đo** trên cùng tài liệu mẫu | Thêm nhóm test `Số đo trên BỘ MẪU CHUNG`: in `DOCX_METRIC sample=… file_bytes=… parse_ms=… blocks=… chars=… images=… image_bytes=… warnings=…` cho 3 mẫu cố định; ma trận 7 tiêu chí + quy trình đo máy thật ở tài liệu so sánh |

### 16.2 Trước → sau (chức năng, cửa vào, mặc định, dữ liệu)
| Hạng mục | Trước commit này (`d50936df`) | Sau commit này |
|---|---|---|
| Nhập `.docx` ở tab Đọc | mở màn đọc bố cục + nạp chữ | cờ tắt ⇒ **chỉ nạp chữ** (như trước THƯ-42); cờ bật ⇒ như cũ |
| Màn đọc bố cục | mặc định | chỉ khi cờ bật |
| Tra từ/TTS, sổ gần đây, quyền/ghi đĩa | không đổi | **không đổi** |
| Xuất `.docx` | có | **giữ nguyên**, không phụ thuộc cờ |
| Cờ build | không có | `DOCX_LAYOUT_POC` (dart-define) |
| Phụ thuộc mới | 0 | **0** |

### 16.3 Test hồi quy cho chính việc hạ mặc định
`test/docx_reader/docx_open_flow_test.dart` → nhóm "Cờ bố cục":
- mặc định build **TẮT** ⇒ `shouldOpenLayoutReader('a.docx') == false` (cả khi đi qua `preferredName`);
- bật cờ ⇒ `.docx` mở bố cục, nhưng `.doc`/`.txt` **vẫn không** (không đổi đuôi giả);
- cờ chỉ đổi trong bộ nhớ tiến trình và `resetToBuildDefault()` trả đúng giá trị build (không đọc mạng/prefs).

### 16.4 Chưa kiểm (giữ nguyên tuyên bố)
- **Cột Artefact chưa đo** — chưa có tên gói/phiên bản/API trong repo; không điền số ước lượng.
- **RAM/tốc độ/APK delta trên máy thật chưa đo**; số duy nhất đo được là `parse_ms` trong CI.
- QA Android chưa kiểm; tệp xuất chưa mở bằng Word/LibreOffice thật.

## 17. Owner 02/01/2027 — "Artefact" là repo engine Rust, đóng gói riêng và nhập khi cần

### 17.1 Xác định
- "Artefact" = **`ArtefactApp/Artefact`** (engine Rust: PDF/Word/Excel/PowerPoint ở bố cục gốc,
  157 tool headless). Không phải một gói pub nào trong `pubspec.yaml` — vì vậy cột "chờ đo"
  trước đây giờ có địa chỉ cụ thể: PLAN-065 (`docs/plans/PLAN-065-artefact-doc-engine-integration.md`)
  trên nhánh `arena/97d1779c-in4up` (head đã xem `8b784182`) + các nhánh con lo **Phase 2–4**.
- Cách dùng: **build engine thành gói riêng** (`.i4upack`, `PackType.nativeEngine`) phát hành ở
  GitHub Release + SHA256SUMS; người dùng **tải hoặc nhập từ file cục bộ** khi cần ⇒ APK không nặng
  thêm cho người không dùng (PLAN-065 §13, đã được owner duyệt 2026-12-29/30).
- Số liệu đã có (nguồn: nhánh PLAN-065): `libartefact.so` arm64 strip **36,8 MB** (run `52663011345`);
  `.so` của shim ≈41 MB (§10.1); rev ghim `da4a929`; lõi MIT/Apache-2.0, **model OCR rust-ocrs là
  CC-BY-SA-4.0** phải kiểm trước khi phát hành gói; iOS chốt **không có engine** (tính năng tự ẩn).

### 17.2 Việc nhánh này làm (không trùng PLAN-065)
- `lib/features/docx_reader/docx_layout_backends.dart`: **thanh ghi** `DocxLayoutBackend(id,
  isAvailable, open)` + `registerEngine` / `unregisterEngine` / `engineAvailable` / `engineRoute`;
  mọi lỗi của gói (ném khi tự kiểm, ném khi dựng route, trả `null`) đều **fail-closed**.
- `DocxOpenSeam.layoutRouteFor()` thứ tự: **engine đã cài → PoC (cờ bật) → đường văn bản**;
  `hasLayoutBackend()` để cổng import chỉ đi nhánh Word khi có ít nhất một backend.
  Cổng import chọn route **ngay trước khi mở** (gói có thể vừa bị gỡ / lệch apiVersion) và
  chữ vẫn được nạp vào `TextProvider` trước đó nên tra từ/đọc to không phụ thuộc backend.
- Nút `read-docx-open-layout` hiện khi **có engine HOẶC cờ PoC bật**; bấm vào dùng cùng thứ tự.
- **Không** viết lại installer/loader/`DocumentEngineGate`/Extension Centre (Tầng 2 của PLAN-065).
- Test: nhóm "Engine pack cắm ngoài (Artefact/PLAN-065)" — 8 ca: mặc định không layout; gói có ⇒
  engine mở kể cả PoC tắt; engine ưu tiên hơn PoC; `isAvailable=false` ⇒ rơi xuống PoC/văn bản;
  gói ném lỗi ⇒ fail-closed; dựng route lỗi ⇒ rơi xuống; gỡ gói ⇒ về như trước; không phải `.docx`
  ⇒ engine **không được gọi**.

### 17.3 Chưa kiểm
- **Chưa có engine nào chạy thật trong app này**: thanh ghi hiện chưa được gói nào gọi (PLAN-065
  chưa merge vào nhánh THƯ-42) ⇒ test chỉ chứng minh **hợp đồng**, không chứng minh engine hoạt động.
- RAM/tốc độ trang đầu/độ giống Word của engine trên máy thật: **chưa đo** (thuộc S5/QA máy thật).
- Dung lượng ZIP của gói phát hành đầu tiên: **chưa có** (ước 35–50 MB từ `.so` 36,8 MB).
- iOS: engine không có; bật PoC trên iOS là quyết định riêng, chưa làm.
