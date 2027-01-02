// lib/features/docx_export/docx_export_service.dart
//
// WORD-READ-EXPORT-001 · THƯ-42 — Xuất `.docx` cho người dùng, đi qua CỔNG
// duy nhất ADR-0029 (`ExportDestinationService`):
//   * Người dùng chủ động lưu/chia sẻ — service này KHÔNG tự gọi, chỉ có
//     phương thức để UI gọi khi người dùng bấm xuất.
//   * Ghi `.part` → fsync → rename / IS_PENDING; trùng tên tự thêm ` (2)`,
//     KHÔNG bao giờ ghi đè tệp cũ; hủy/lỗi ném ngoại lệ cho UI xử lý.
//   * Không gửi mạng — mọi thứ cục bộ.

import 'dart:typed_data';

import 'package:in4up/core/files/export_destination.dart';
import 'package:in4up/core/files/export_destination_service.dart';

import 'docx_export_document.dart';
import 'docx_writer.dart';

class DocxExportService {
  DocxExportService({ExportDestinationService? destinations})
      : _destinations = destinations ?? ExportDestinationService();

  final ExportDestinationService _destinations;

  /// Dựng bytes `.docx` (thuần — dùng được cho test/preview không cần đích).
  static Uint8List buildBytes(DocxExportDocument doc) => DocxWriter.write(doc);

  /// Xuất [doc] ra đích hiện hành (hoặc [destination] truyền tay).
  /// Trả về tệp đã lưu; ném ngoại lệ nếu người dùng huỷ chọn đích hoặc
  /// ghi đĩa lỗi — UI bắt và hiển thị, không nuốt lỗi.
  Future<ExportSavedFile> exportDocument(
    DocxExportDocument doc, {
    required String fileName,
    ExportDestination? destination,
  }) async {
    final bytes = DocxWriter.write(doc);
    final withExt = fileName.toLowerCase().endsWith('.docx')
        ? fileName
        : '$fileName.docx';
    return _destinations.exportBytes(
      bytes: bytes,
      desiredFileName: withExt,
      destination: destination,
      mimeType: DocxWriter.mimeType,
    );
  }
}
