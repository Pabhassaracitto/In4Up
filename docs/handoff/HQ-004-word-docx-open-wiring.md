# HQ-004 — `WORD-READ-EXPORT-001`: bàn giao wiring mở `.docx` cho nhánh cổng import

- **Từ (nhánh):** `arena/1d5d257e-in4up` (WORD-READ-EXPORT-001, THƯ 42)
- **Đến (nhánh):** `arena/01a0251e-in4up` (cổng tích hợp) → nhánh sửa
  import `#387`
- **Mã việc:** `WORD-READ-EXPORT-001`
- **Trạng thái:** ⏳ mở (cần #387 nối 1 seam)

## 1. Vì sao bàn giao (mọi entry tự nhiên đều đang bị sửa)

Nghiệm thu thư 42 yêu cầu "mở `.docx` do người dùng chọn ngay trong
In4Up". Màn đọc đã xong ở nhánh này:

```
lib/features/docx_reader/docx_reader_screen.dart
  static material.Route<void> route(String filePath)
```

Nhưng đường vào tự nhiên đều trùng file PR đang mở:

| Entry | File | PR đang sửa |
|---|---|---|
| Luồng mở docx → chữ thuần → tab Đọc | `lib/providers/text_provider.dart` (~700–780) | #385/#386 |
| Phân loại + router tệp đến | `incoming_file_classifier.dart`, `incoming_file_router.dart`, `unified_read_import_service.dart` | #387 |
| Nút chọn tệp / thẻ gần đây | `library_add_sheet.dart`, `recent_file_card.dart`, `quick_library_sheet.dart`, `library_screen.dart` | #387 |
| `main.dart`, `empty_state_widget.dart` | đã redirect ReadLibraryScreen | #387 |

Sửa ở đây = xung đột chắc chắn với #387 + vi phạm "một nhánh = một việc".
Nhánh này **không đụng** các file trên (đối chiếu `gh pr view --json files`).

## 2. Yêu cầu cho #387 (1 seam)

Khi phân loại/router xác định tệp là `.docx` (đã có
`looksLikeZip` + `.docx` extension hoặc hints hiện hữu):

```dart
// Trước (đang làm): đưa vào chữ thuần → tab Đọc
// Sau: mở màn đọc gần nguyên bản (vẫn CÙNG tab Đọc, vị trí đọc giữ nguyên)
Navigator.of(context).push(DocxReaderScreen.route(path));
```

- Chế độ "văn bản thuần" nằm **bên trong** màn đọc (nút toggle) — giữ
  nguyên đường tra từ/đọc to/selection, không phá pipeline hiện hữu.
- `.doc` cũ / EncryptedPackage: màn đọc tự hiện hint đúng loại
  (`docx_open_messages.dart`) — KHÔNG tự chuyển đuôi.
- Nếu #387 đã đổi tên/route luồng đọc: chỉ cần giữ nguyên semantics
  "mở tệp → màn đọc"; API màn đọc là `route(filePath)` — không phụ thuộc
  luồng cũ.

## 3. Bằng chứng đã có (để #387 tự kiểm)

- `test/docx_reader/docx_rich_parser_test.dart` + `docx_writer_test.dart`
  chạy trong CI (app_analyze.yml, step `word-read-export-tests`).
- Báo cáo: `docs/Bangiao/THU-42-KHAO-SAT-DOCX-READ-EXPORT.md` (§4 wiring,
  §9 nghiệm thu).
- i18n: 13 chuỗi chrome đã có English trong
  `tool/legacy_ui_english_overrides.json`; **cổng** cần regen
  `generated_legacy_ui_fallbacks.dart` + pack key 8 locale (ghi vào PR).

## 4. Nếu quá 2 vòng không phản hồi

Chạy theo hướng ghi trong MAILBOX: ghi chú "tự quyết vì quá hạn" — nghĩa
là wiring vẫn làm theo §2 (mọi entry đã được HQ-004 xác nhận là seam của
#387), nhưng KHÔNG đụng file khác của #387 ngoài seam tối thiểu.
