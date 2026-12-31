// PLAN-065 Phase A — Nhập XFDF: chiều ngược của pdf_xfdf_export.dart.
//
// Trước đây XFDF chỉ là chiều XUẤT ("ta không nhập lại nó"). Nay nhập lại
// được để highlight/ghi chú làm bằng app khác (Artefact, Acrobat, xodo...)
// về lại đúng trang — điều kiện để In4Up mở cửa cho luồng "sửa bằng app
// ngoài rồi mang về" của PLAN-065. Ba luật giữ nguyên như chiều xuất:
//  * `page` trong XFDF là **0-based** — trùng `PdfAnnotation.pageIndex`.
//  * `rect` là `left bottom right top` (gốc dưới-trái) → dựng lại bằng
//    `Rect.fromLTRB(left, top, right, bottom)` — KHÔNG lật trục, KHÔNG đổi
//    quy ước đã lưu (ADR-0003, quy tắc vàng #3).
//  * `quadpoints` là các bộ 4 điểm (trên-trái, trên-phải, dưới-trái,
//    dưới-phải) theo từng dòng — mỗi bộ thành một `lineRects`.
//
// Giới hạn trung thực của định dạng (nói rõ thay vì giả vờ):
//  * In4Up chỉ có 3 loại annotation. `underline/strikeout/squiggly` nhập
//    thành highlight; square/circle/ink/stamp/link... bị BỎ QUA và đếm vào
//    `skippedCount` để UI báo lại, không im lặng mất.
//  * XFDF không có trường "chữ đã chọn" tách riêng: `<contents>` của
//    highlight (app khác thường để chú thích ở đó) vào `selectedText`.
//    Vòng tròn xuất→nhập của chính In4Up vì thế giữ được nội dung hiển thị
//    nhưng mất phân biệt note-vs-selectedText như bản gốc.
//  * Nhiều `<highlight>` cùng `name` + cùng trang + cùng loại (đúng khuôn
//    chiều xuất của ta: một annotation nhiều dòng = nhiều phần tử dùng chung
//    `name`) được GỘP lại thành một annotation với `lineRects` đầy đủ.
//
// Parser viết tay theo khuôn tokenizer nhỏ (như cách Artefact đọc OPML và
// như tinh thần "đọc được cả khi file hỏng một phần" của sidecar): không
// thêm dependency XML, một phần tử hỏng không làm hỏng cả tệp.
import 'dart:ui' show Color, Rect;

import '../models/pdf_annotation.dart';
import 'pdf_xfdf_export.dart' show kPdfXfdfDefaultHighlightArgb;

/// Trần ký tự đầu vào — tệp chú thích thật hiếm khi quá vài MB; trần này
/// chặn file lạ khổng lồ làm parser tốn bộ nhớ vô ích.
const int kPdfXfdfMaxChars = 16 * 1024 * 1024;

/// Vì sao một tệp XFDF không nhập được gì (UI dịch qua messageKey).
enum PdfXfdfProblem {
  /// Không thấy dấu hiệu XFDF/annot trong nội dung.
  notXfdf,

  /// Vượt trần kích thước.
  tooLarge,

  /// Không có annotation nào dùng được (rỗng, lỗi hết, hoặc chỉ có loại
  /// không chuyển đổi được).
  noUsableAnnotations,
}

/// Kết quả phân tích một tệp XFDF. Không bao giờ ném.
final class PdfXfdfParseResult {
  const PdfXfdfParseResult({
    required this.annotations,
    this.problem,
    this.skippedCount = 0,
    this.targetFileName,
  });

  /// Annotation đã gộp theo `name` (nếu có), sẵn sàng đưa vào
  /// `PdfReaderController.importAnnotations` (nơi cấp id mới + merge).
  final List<PdfAnnotation> annotations;

  /// Khác null ⇒ không nhập được; UI hiện `problemKey` tương ứng.
  final PdfXfdfProblem? problem;

  /// Số phần tử markup bị bỏ qua vì loại không chuyển đổi được hoặc
  /// hình học hỏng — để UI báo "bỏ qua N chú thích không hỗ trợ".
  final int skippedCount;

  /// Tên file PDF đích ghi trong `<aux name="filename">` nếu có — để UI
  /// cảnh báo khi tệp trỏ tới tài liệu khác.
  final String? targetFileName;

  bool get isSuccess => problem == null;

  /// Key catalog cho lý do thất bại (UI không so chuỗi tiếng Việt).
  String get problemKey => switch (problem) {
        PdfXfdfProblem.notXfdf => 'File này không phải tệp XFDF',
        PdfXfdfProblem.tooLarge => 'Tệp XFDF quá lớn',
        PdfXfdfProblem.noUsableAnnotations =>
          'Tệp XFDF không có chú thích nào dùng được',
        null => 'File này không phải tệp XFDF',
      };
}

/// Các phần tử markup chuyển đổi được sang 3 loại annotation của In4Up.
const Set<String> _convertibleTags = {
  'highlight',
  'underline',
  'strikeout',
  'squiggly',
  'text',
};

/// Markup PDF có thật nhưng In4Up không có loại tương ứng ⇒ bỏ qua + đếm.
const Set<String> _skippedTags = {
  'square',
  'circle',
  'polygon',
  'polyline',
  'line',
  'ink',
  'freetext',
  'stamp',
  'link',
  'caret',
  'fileattachment',
  'sound',
  'movie',
  'widget',
  'printermark',
  'trapnet',
  'watermark',
  '3d',
  'redact',
};

/// Phân tích nội dung XFDF thành annotation. Không bao giờ ném.
PdfXfdfParseResult parsePdfXfdf(String raw) {
  if (raw.length > kPdfXfdfMaxChars) {
    return const PdfXfdfParseResult(
      annotations: [],
      problem: PdfXfdfProblem.tooLarge,
    );
  }
  final lower = raw.toLowerCase();
  if (!lower.contains('<xfdf') && !lower.contains('<annot')) {
    return const PdfXfdfParseResult(
      annotations: [],
      problem: PdfXfdfProblem.notXfdf,
    );
  }

  final targetFileName = _extractTargetFileName(raw);
  var skipped = 0;

  // Gom theo khoá gộp: name (khi có) + trang + loại. Phần tử không có name
  // đứng riêng theo chỉ số của nó.
  final order = <String>[];
  final byKey = <String, _PendingAnnotation>{};

  final tagPattern = RegExp(
    '<(${_convertibleTags.union(_skippedTags).join('|')})'
    r'\b([^>]*?)(/?)>',
    caseSensitive: false,
  );
  var ordinal = 0;
  for (final tagMatch in tagPattern.allMatches(raw)) {
    final tag = tagMatch.group(1)!.toLowerCase();
    final attrsRaw = tagMatch.group(2) ?? '';
    final selfClosing = (tagMatch.group(3) ?? '') == '/';
    final body = selfClosing
        ? ''
        : _elementBody(raw, tagMatch.end, tag);
    ordinal++;

    if (!_convertibleTags.contains(tag)) {
      skipped++;
      continue;
    }

    final attrs = _parseAttrs(attrsRaw);
    final page = int.tryParse(attrs['page'] ?? '');
    final rects = _rectsFrom(attrs);
    if (page == null || page < 0 || rects.isEmpty) {
      skipped++;
      continue;
    }

    final isNote = tag == 'text';
    final contents = _contentsOf(body);
    final name = (attrs['name'] ?? '').trim();
    final key = name.isNotEmpty
        ? 'named:$name|$page|${isNote ? 'note' : 'highlight'}'
        : 'solo:$ordinal';

    final pending = byKey[key];
    if (pending == null) {
      byKey[key] = _PendingAnnotation(
        pageIndex: page,
        isNote: isNote,
        color: _colorFrom(attrs['color']),
        contents: contents,
        createdAt: _dateFrom(attrs['created']),
        idHint: name.isNotEmpty ? name : 'xfdf-$ordinal',
        rects: rects,
      );
      order.add(key);
    } else {
      pending.rects.addAll(rects);
    }
  }

  final annotations = <PdfAnnotation>[
    for (final key in order) byKey[key]!.build(),
  ];
  if (annotations.isEmpty) {
    return PdfXfdfParseResult(
      annotations: const [],
      problem: PdfXfdfProblem.noUsableAnnotations,
      skippedCount: skipped,
      targetFileName: targetFileName,
    );
  }
  return PdfXfdfParseResult(
    annotations: List.unmodifiable(annotations),
    skippedCount: skipped,
    targetFileName: targetFileName,
  );
}

/// Phần tử đang gom nhiều dòng (quadpoints/rect) của cùng một annotation.
final class _PendingAnnotation {
  _PendingAnnotation({
    required this.pageIndex,
    required this.isNote,
    required this.color,
    required this.contents,
    required this.createdAt,
    required this.idHint,
    required this.rects,
  });

  final int pageIndex;
  final bool isNote;
  final Color color;
  final String contents;
  final DateTime createdAt;
  final String idHint;
  final List<Rect> rects;

  PdfAnnotation build() {
    var left = rects.first.left;
    var top = rects.first.top;
    var right = rects.first.right;
    var bottom = rects.first.bottom;
    for (final r in rects.skip(1)) {
      if (r.left < left) left = r.left;
      if (r.top > top) top = r.top;
      if (r.right > right) right = r.right;
      if (r.bottom < bottom) bottom = r.bottom;
    }
    final bounds = Rect.fromLTRB(left, top, right, bottom);
    return PdfAnnotation(
      id: idHint,
      pageIndex: pageIndex,
      bounds: bounds,
      lineRects: List.unmodifiable(rects),
      selectedText: isNote ? '' : contents,
      note: isNote ? (contents.isEmpty ? null : contents) : null,
      color: color,
      type: isNote ? AnnotationType.note : AnnotationType.highlight,
      createdAt: createdAt,
    );
  }
}

/// Thân phần tử: từ sau thẻ mở tới thẻ đóng cùng tên (lồng nhau cùng tên
/// trong markup annotation thực tế không xảy ra).
String _elementBody(String raw, int from, String tag) {
  final close = RegExp('</$tag\\s*>', caseSensitive: false)
      .firstMatch(raw.substring(from));
  if (close == null) return '';
  return raw.substring(from, from + close.start);
}

String _contentsOf(String body) {
  if (body.isEmpty) return '';
  final match = RegExp(
    r'<contents(?:-richtext)?[^>]*>(.*?)</contents(?:-richtext)?>',
    caseSensitive: false,
    dotAll: true,
  ).firstMatch(body);
  if (match == null) return '';
  // Bỏ tag thật trước, rồi mới giải entity — để `&lt;b&gt;` trong chữ vẫn là
  // chữ, không bị hiểu nhầm thành thẻ rồi xoá mất.
  final withoutTags = match.group(1)!.replaceAll(RegExp(r'<[^>]*>'), '');
  return _unescapeXml(withoutTags).trim();
}

String? _extractTargetFileName(String raw) {
  for (final match in RegExp(r'<aux\b([^>]*?)/?>', caseSensitive: false)
      .allMatches(raw)) {
    final attrs = _parseAttrs(match.group(1) ?? '');
    if ((attrs['name'] ?? '').trim().toLowerCase() != 'filename') continue;
    final value = (attrs['value'] ?? '').trim();
    return value.isEmpty ? null : _unescapeXml(value);
  }
  return null;
}

Map<String, String> _parseAttrs(String raw) {
  final out = <String, String>{};
  for (final m in RegExp(r'''([\w:.-]+)\s*=\s*(?:"([^"]*)"|'([^']*)')''')
      .allMatches(raw)) {
    final key = m.group(1)!.toLowerCase();
    out[key] = m.group(2) ?? m.group(3) ?? '';
  }
  return out;
}

/// Rects dùng được: quadpoints (mỗi bộ 8 số = một dòng) nếu có và đúng
/// khuôn; không thì một rect duy nhất từ thuộc tính `rect`.
List<Rect> _rectsFrom(Map<String, String> attrs) {
  final quads = attrs['quadpoints'];
  if (quads != null) {
    final nums = _numbers(quads);
    if (nums.length >= 8 && nums.length % 8 == 0) {
      final rects = <Rect>[];
      for (var i = 0; i < nums.length; i += 8) {
        final xs = [nums[i], nums[i + 2], nums[i + 4], nums[i + 6]];
        final ys = [nums[i + 1], nums[i + 3], nums[i + 5], nums[i + 7]];
        final rect = Rect.fromLTRB(
          xs.reduce((a, b) => a < b ? a : b),
          ys.reduce((a, b) => a > b ? a : b),
          xs.reduce((a, b) => a > b ? a : b),
          ys.reduce((a, b) => a < b ? a : b),
        );
        if (_isUsable(rect)) rects.add(rect);
      }
      if (rects.isNotEmpty) return rects;
    }
  }
  final rectAttr = attrs['rect'];
  if (rectAttr == null) return const [];
  final nums = _numbers(rectAttr);
  if (nums.length < 4) return const [];
  // rect = left bottom right top → Rect.fromLTRB(left, top, right, bottom).
  final rect = Rect.fromLTRB(nums[0], nums[3], nums[2], nums[1]);
  return _isUsable(rect) ? [rect] : const [];
}

/// Cùng phép kiểm tra với `PdfAnnotation.hasValidBounds`: rect PDF y-up có
/// `top > bottom` (height âm) nên KHÔNG dựa vào `Rect.isEmpty`.
bool _isUsable(Rect r) =>
    r != Rect.zero && r.width > 0 && (r.top - r.bottom).abs() > 0;

List<double> _numbers(String raw) => [
      for (final m in RegExp(r'-?\d+(?:\.\d+)?').allMatches(raw))
        double.tryParse(m.group(0)!) ?? double.nan,
    ].where((v) => !v.isNaN).toList(growable: false);

/// `#RRGGBB` của XFDF → `Color` đục. Sai khuôn ⇒ màu mặc định của chiều
/// xuất, để highlight nhập về luôn đọc được.
Color _colorFrom(String? raw) {
  final hex = (raw ?? '').trim();
  final match = RegExp(r'^#([0-9a-fA-F]{6})$').firstMatch(hex);
  if (match == null) return const Color(kPdfXfdfDefaultHighlightArgb);
  final value = int.tryParse(match.group(1)!, radix: 16);
  if (value == null) return const Color(kPdfXfdfDefaultHighlightArgb);
  return Color(0xFF000000 | value);
}

DateTime _dateFrom(String? raw) {
  final parsed = DateTime.tryParse((raw ?? '').trim());
  return parsed ?? DateTime.fromMillisecondsSinceEpoch(0);
}

/// Giải entity XML gồm cả dạng số thập phân/hex. Entity lạ giữ nguyên.
String _unescapeXml(String raw) {
  return raw.replaceAllMapped(
    RegExp(r'&(#x[0-9a-fA-F]+|#\d+|amp|lt|gt|quot|apos);'),
    (m) {
      final token = m.group(1)!;
      switch (token) {
        case 'amp':
          return '&';
        case 'lt':
          return '<';
        case 'gt':
          return '>';
        case 'quot':
          return '"';
        case 'apos':
          return "'";
      }
      final code = token.startsWith('#x')
          ? int.tryParse(token.substring(2), radix: 16)
          : int.tryParse(token.substring(1));
      if (code == null || code < 0 || code > 0x10FFFF) return m.group(0)!;
      return String.fromCharCode(code);
    },
  );
}
