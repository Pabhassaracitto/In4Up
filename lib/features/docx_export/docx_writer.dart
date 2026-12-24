// lib/features/docx_export/docx_writer.dart
//
// WORD-READ-EXPORT-001 · THƯ-42 — Tự viết gói `.docx` tối thiểu hợp lệ
// (OOXML) từ [DocxExportDocument], KHÔNG thêm dependency: ZIP nén bằng
// `archive` (đã có trong pubspec, MIT), XML tự dựng.
//
// Bất biến (đúng thư nghiệm thu):
//   * Unicode giữ nguyên (UTF-8, escape XML đúng chỗ — không mất dấu).
//   * Cấu trúc đoạn (`w:p`) và cặp dữ liệu giữ đúng — không tự tạo bản
//     dịch, không bịa format ngoài mô hình đầu vào.
//   * Không ghi đè nguồn: file sinh ra chỉ để `ExportDestinationService`
//     ghi đích (cổng ADR-0029 tự thêm ` (2)` khi trùng tên).
//   * Không có nội dung network.

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'docx_export_document.dart';

class DocxWriter {
  DocxWriter._();

  static const String mimeType =
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document';

  /// Dựng bytes `.docx` hoàn chỉnh. Ném [StateError] nếu nén ZIP thất bại.
  static Uint8List write(DocxExportDocument doc) {
    final documentXml = _documentXml(doc);
    final contentTypes = _contentTypesXml(hasTitle: doc.title.isNotEmpty);
    final rels = _relsXml(hasTitle: doc.title.isNotEmpty);

    final archive = Archive();
    _add(archive, '[Content_Types].xml', contentTypes);
    _add(archive, '_rels/.rels', rels);
    _add(archive, 'word/document.xml', documentXml);
    if (doc.title.isNotEmpty) {
      _add(archive, 'docProps/core.xml', _coreXml(doc.title));
    }

    final encoded = ZipEncoder().encode(archive);
    if (encoded == null) {
      throw const StateError('docx-zip-encode-failed');
    }
    return Uint8List.fromList(encoded);
  }

  static void _add(Archive archive, String name, String xml) {
    final bytes = utf8.encode(xml);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  // ── XML phần ────────────────────────────────────────────────

  static String _contentTypesXml({required bool hasTitle}) {
    final titleType = hasTitle
        ? '<Override PartName="/docProps/core.xml" '
            'ContentType="application/vnd.openxmlformats-package.core-properties+xml"/>'
        : '';
    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
        '<Default Extension="rels" '
        'ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
        '<Default Extension="xml" ContentType="application/xml"/>'
        '<Override PartName="/word/document.xml" '
        'ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
        '$titleType'
        '</Types>';
  }

  static String _relsXml({required bool hasTitle}) {
    final coreRel = hasTitle
        ? '<Relationship Id="rId2" '
            'Type="http://schemas.openxmlformats.org/package/2006/relationships/core-properties" '
            'Target="docProps/core.xml"/>'
        : '';
    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" '
        'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" '
        'Target="word/document.xml"/>'
        '$coreRel'
        '</Relationships>';
  }

  static String _coreXml(String title) {
    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<cp:coreProperties '
        'xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" '
        'xmlns:dc="http://purl.org/dc/elements/1.1/">'
        '<dc:title>${escapeXml(title)}</dc:title>'
        '</cp:coreProperties>';
  }

  static String _documentXml(DocxExportDocument doc) {
    final body = StringBuffer();
    for (final block in doc.blocks) {
      switch (block) {
        case final DocxExportParagraph p:
          body.write(_paragraphXml(p));
        case final DocxExportTable t:
          body.write(_tableXml(t));
      }
    }
    // sectPr bắt buộc ở cuối body: trang A4, lề 1 inch.
    const sectPr =
        '<w:sectPr>'
        '<w:pgSz w:w="11906" w:h="16838"/>'
        '<w:pgMar w:top="1440" w:right="1440" w:bottom="1440" '
        'w:left="1440" w:header="720" w:footer="720"/>'
        '</w:sectPr>';
    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<w:document '
        'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
        '<w:body>'
        '$body'
        '$sectPr'
        '</w:body>'
        '</w:document>';
  }

  static const List<int> _headingSizesHalfPoints =
      <int>[32, 28, 24, 22, 20, 18]; // 16pt … 9pt+ — to dần ở mức 6
  static const List<int> _headingOutline = <int>[0, 1, 2, 3, 4, 5];

  static String _paragraphXml(DocxExportParagraph p) {
    if (p.runs.isEmpty &&
        p.headingLevel == 0 &&
        p.align == DocxExportAlign.left) {
      return '<w:p/>';
    }
    final buf = StringBuffer('<w:p>');
    final needsPPr =
        p.headingLevel > 0 || p.align != DocxExportAlign.left;
    if (needsPPr) {
      buf.write('<w:pPr>');
      if (p.headingLevel > 0) {
        final idx = (p.headingLevel - 1).clamp(0, 5).toInt();
        // styleId chuẩn của Word + outlineLvl — parser tự nhận ra cả hai.
        buf.write('<w:pStyle w:val="Heading${idx + 1}"/>');
        buf.write('<w:outlineLvl w:val="${_headingOutline[idx]}"/>');
      }
      final jc = switch (p.align) {
        DocxExportAlign.center => 'center',
        DocxExportAlign.right => 'right',
        DocxExportAlign.justify => 'both',
        DocxExportAlign.left => null,
      };
      if (jc != null) buf.write('<w:jc w:val="$jc"/>');
      buf.write('</w:pPr>');
    }

    // Tiêu đề: in đậm + cỡ to trực tiếp (không phụ thuộc styles.xml).
    final headingIdx = p.headingLevel > 0
        ? (p.headingLevel - 1).clamp(0, 5).toInt()
        : -1;

    for (final run in p.runs) {
      buf.write('<w:r>');
      final needsRPr = run.bold ||
          run.italic ||
          run.underline ||
          run.strike ||
          run.colorHex != null ||
          run.sizeHalfPoints != null ||
          headingIdx >= 0;
      if (needsRPr) {
        buf.write('<w:rPr>');
        if (run.bold || headingIdx >= 0) buf.write('<w:b/>');
        if (run.italic) buf.write('<w:i/>');
        if (run.underline) buf.write('<w:u w:val="single"/>');
        if (run.strike) buf.write('<w:strike/>');
        final color = run.colorHex;
        if (color != null && RegExp(r'^[0-9A-Fa-f]{6}$').hasMatch(color)) {
          buf.write('<w:color w:val="${color.toUpperCase()}"/>');
        }
        final sz = run.sizeHalfPoints ??
            (headingIdx >= 0 ? _headingSizesHalfPoints[headingIdx] : null);
        if (sz != null && sz > 0) buf.write('<w:sz w:val="$sz"/>');
        buf.write('</w:rPr>');
      }
      // Xuống dòng thật trong text → <w:br/>; còn lại escape Unicode.
      final segments = run.text.split('\n');
      for (var i = 0; i < segments.length; i++) {
        if (i > 0) buf.write('<w:br/>');
        if (segments[i].isNotEmpty) {
          buf.write('<w:t xml:space="preserve">${escapeXml(segments[i])}</w:t>');
        }
      }
      if (run.text.isEmpty) {
        buf.write('<w:t xml:space="preserve"></w:t>');
      }
      buf.write('</w:r>');
    }
    buf.write('</w:p>');
    return buf.toString();
  }

  static String _tableXml(DocxExportTable t) {
    if (t.rows.isEmpty) return '';
    var colCount = 0;
    for (final row in t.rows) {
      if (row.length > colCount) colCount = row.length;
    }
    if (colCount == 0) return '';
    // Rộng trang A4 trừ lề: 9026 twips chia đều.
    const usableTwips = 9026;
    final colTwips = usableTwips ~/ colCount;

    const border = 'single';
    final borders = StringBuffer('<w:tblBorders>');
    for (final side in const [
      'top',
      'left',
      'bottom',
      'right',
      'insideH',
      'insideV',
    ]) {
      borders.write(
        '<w:$side w:val="$border" w:sz="4" w:space="0" w:color="auto"/>',
      );
    }
    borders.write('</w:tblBorders>');

    final buf = StringBuffer('<w:tbl>');
    buf.write(
      '<w:tblPr><w:tblW w:w="0" w:type="auto"/>'
      '$borders</w:tblPr>',
    );
    buf.write('<w:tblGrid>');
    for (var i = 0; i < colCount; i++) {
      buf.write('<w:gridCol w:w="$colTwips"/>');
    }
    buf.write('</w:tblGrid>');

    for (final row in t.rows) {
      buf.write('<w:tr>');
      for (var c = 0; c < colCount; c++) {
        final cell = c < row.length ? row[c] : const DocxExportCell();
        buf.write('<w:tc>');
        buf.write(
          '<w:tcPr><w:tcW w:w="$colTwips" w:type="dxa"/></w:tcPr>',
        );
        if (cell.paragraphs.isEmpty) {
          buf.write('<w:p/>');
        } else {
          for (final p in cell.paragraphs) {
            buf.write(_paragraphXml(p));
          }
        }
        buf.write('</w:tc>');
      }
      buf.write('</w:tr>');
    }
    buf.write('</w:tbl>');
    return buf.toString();
  }

  /// Escape XML cho text/attribute — giữ nguyên ký tự Unicode phía trong.
  static String escapeXml(String text) {
    final buf = StringBuffer();
    for (final rune in text.runes) {
      switch (rune) {
        case 0x26:
          buf.write('&amp;');
        case 0x3C:
          buf.write('&lt;');
        case 0x3E:
          buf.write('&gt;');
        case 0x22:
          buf.write('&quot;');
        case 0x27:
          buf.write('&apos;');
        default:
          buf.writeCharCode(rune);
      }
    }
    return buf.toString();
  }
}
