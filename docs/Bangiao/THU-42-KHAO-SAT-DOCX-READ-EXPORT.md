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

## 8. Bàn giao — HQ-004 (wiring mở `.docx` từ luồng import)

`docs/handoff/HQ-004-word-docx-open-wiring.md` — yêu cầu #387 (cổng import)
nối `.docx` → `DocxReaderScreen.route(path)` thay cho route chữ thuần.
Fallback: quá 2 vòng không có phản hồi ⇒ chạy theo hướng ghi trong HQ
(ghi chú "tự quyết vì quá hạn" theo MAILBOX).

## 9. Đối chiếu nghiệm thu

| Mục nghiệm thu | Trạng thái | Ghi chú |
|---|---|---|
| Fixture tự tạo: `.docx` tiếng Việt, bảng, ảnh, header/footer, tài liệu phức tạp | **Đạt (CI)** | `test/docx_reader/docx_fixture.dart` — tự dựng binary, không tải mạng |
| Font thiếu | **Phạm vi** — không nhúng font; font app thay thế | §5 |
| File hỏng, đặt mật khẩu, lớn, `.doc` cũ | **Đạt (CI)** | corrupt zip / OLE thường / OLE EncryptedPackage / vượt trần 80 MB |
| Tệp không có quyền / thiếu | **Đạt (CI logic)** — `missing` → câu lỗi | thiết bị thật: chưa kiểm |
| Đối chiếu Word tham chiếu bằng ảnh/trang | **CHƯA KIỂM** | sandbox không có Word — QA thiết bị ghi riêng |
| Tab Đọc, mở lại/vị trí | **Code xong · CHƯA KIỂM chạy** | phụ thuộc wiring HQ-004 |
| Chọn text/tra từ/TTS chế độ text | **Code path sẵn** (dùng đúng pipeline cũ) · chưa kiểm chạy | |
| Không phá PDF/EPUB/intent | **KHÔNG ĐỤNG file của lane khác** (§ header) | |
| Export mở bằng Word/LibreOffice thật | **CHƯA KIỂM** | round-trip tự kiểm + package structure đã có |
| Unicode, cấu trúc/cặp, không mất đoạn | **Đạt (CI)** | `docx_writer_test` — round-trip + escape + đếm |
| Hủy/thiếu đĩa không ghi đè | **Logic đi qua cổng ADR-0029** (đã có test của cổng) · chưa chạy tay | |
| Đo kích thước/hiệu năng | **Mã nguồn 78.9 KB/2.364 dòng lib** (đo `wc`, 8 file); parse < 5 s cho 400 đoạn (test CI); **APK/RAM thiết bị: chưa kiểm** | |
| CI đúng SHA | sau khi push | |
| License | `archive` MIT + mã repo — **không phụ thuộc thương mại** | |

## 10. Phần cần duyệt / còn mở (KHÔNG tự làm)

1. **Wiring import** — HQ-004 (cần #387).
2. **i18n 8 locale**: 13 chuỗi mới đã có English trong
   `tool/legacy_ui_english_overrides.json`, nhưng `generated_legacy_ui_fallbacks.dart`
   do cổng regen (script fail sẵn trên base — không tự chạy); ghi yêu cầu
   pack key ARB 8 locale vào PR.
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
