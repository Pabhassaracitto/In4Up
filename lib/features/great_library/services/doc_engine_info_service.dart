// lib/features/great_library/services/doc_engine_info_service.dart
//
// PLAN-065 Phase 1 (lát cắt 2) — đọc thông tin tài liệu và trích văn bản
// bằng Document Engine qua DocEngineToolRunner: hai tool CHỈ-ĐỌC đã
// whitelist (`doc_info`, `text_extract`). Tầng này bọc runner bằng kiểu
// trả về có tên để UI (sheet công cụ trong PDF reader) không phải tự
// bóc JSON của engine.
//
// Kỷ luật vắng mặt giữ nguyên từ runner: engine chưa cài/không hỗ trợ
// ⇒ trả null. Lỗi engine (kể cả needsPassword) ném nguyên
// DocEngineException để tầng gọi phân loại bằng `kind`.

import 'doc_engine_tool_runner.dart';

/// Một trang theo `doc_info` của engine: số trang 1-based, nhãn trang
/// (labelNumbering), khổ hiển thị (pt) và góc xoay áp dụng.
class DocEnginePageInfo {
  const DocEnginePageInfo({
    required this.page,
    required this.label,
    required this.width,
    required this.height,
    required this.rotation,
  });

  final int page;
  final String label;
  final double width;
  final double height;
  final int rotation;
}

/// Kết quả `doc_info` rút gọn cho UI: metadata đáng hiển thị + trang.
class DocEngineInfo {
  const DocEngineInfo({
    required this.pageCount,
    this.title,
    this.author,
    this.name,
    this.pages = const <DocEnginePageInfo>[],
    this.dirty = false,
    this.canUndo = false,
    this.canRedo = false,
    this.undoLabel,
    this.redoLabel,
  });

  final int pageCount;
  final String? title;
  final String? author;

  /// Tài liệu trong phiên engine có thay đổi chưa lưu (từ
  /// `document.dirty` của engine) — sheet công cụ dùng để hiện/hiện
  /// nút lưu và hoàn tác.
  final bool dirty;

  /// Còn bước hoàn tác/làm lại trong ngăn xếp của engine
  /// (`document.undo`/`redo`). Engine trả NHÃN của bước sẽ gỡ (chuỗi
  /// như "Rotate pages"), `null` khi ngăn xếp rỗng — không phải bool.
  final bool canUndo;
  final bool canRedo;

  /// Nhãn engine đặt cho bước hoàn tác/làm lại kế tiếp (`document.undo`
  /// /`document.redo` dạng chữ), null khi không có bước nào.
  final String? undoLabel;
  final String? redoLabel;

  /// Tên file/tài liệu engine báo qua `document.name` (dự phòng khi
  /// tài liệu không có Title trong metadata).
  final String? name;
  final List<DocEnginePageInfo> pages;
}

/// Một trả lời trong chuỗi ghi chú theo `comment_list`: tác giả và
/// nội dung (trang/index của chính trả lời ít khi cần cho UI hiển thị).
class DocCommentReply {
  const DocCommentReply({this.author, required this.contents});

  final String? author;
  final String contents;
}

/// Một ghi chú trong file theo `comment_list` (đã gồm các trả lời
/// lồng trực tiếp). [page]/[index] 1-based khớp với `comment_reply`.
class DocComment {
  const DocComment({
    required this.page,
    required this.index,
    this.id,
    this.type,
    this.author,
    required this.contents,
    this.replies = const <DocCommentReply>[],
  });

  final int page;
  final int index;
  final String? id;
  final String? type;
  final String? author;
  final String contents;
  final List<DocCommentReply> replies;
}

/// Bóc JSON `comment_list`: `{count, comments:[{page,index,id,type,
/// author,contents,replies:[{author,contents}]}]}`. Thiếu trường dùng
/// dự phòng; không ném với JSON lạ.
List<DocComment> parseDocEngineComments(Object? json) {
  final raw = _asMap(json)['comments'];
  if (raw is! List) return const <DocComment>[];
  return [
    for (var i = 0; i < raw.length; i++)
      () {
        final c = _asMap(raw[i]);
        final rawReplies = c['replies'];
        return DocComment(
          page: _asInt(c['page'], 1),
          index: _asInt(c['index'], i + 1),
          id: _asString(c['id']),
          type: _asString(c['type']),
          author: _asString(c['author']),
          contents: c['contents']?.toString() ?? '',
          replies: [
            if (rawReplies is List)
              for (final r in rawReplies)
                DocCommentReply(
                  author: _asString(_asMap(r)['author']),
                  contents: _asMap(r)['contents']?.toString() ?? '',
                ),
          ],
        );
      }(),
  ];
}

/// Một field biểu mẫu AcroForm theo `form_fields` (PLAN-065 Phase 3 S2).
/// Chỉ mang dữ liệu ĐỌC từ engine: tên, loại, giá trị hiện tại, nhãn lựa
/// chọn (nếu có), trang/khoá khung theo quy ước hiển thị của engine.
///
/// [value] là giá trị ĐÃ bóc theo loại: chuỗi cho text/combo/radio (radio
/// = option đang chọn, null khi chưa chọn), bool cho checkbox, danh sách
/// chuỗi cho list nhiều lựa chọn — giữ nguyên dạng engine trả để tầng
/// `form_fill` đọc lại đúng kiểu (xem `form_fill.values`).
class DocEngineFormField {
  const DocEngineFormField({
    required this.name,
    required this.type,
    this.value,
    this.options = const <String>[],
    this.page,
    this.readOnly = false,
    this.required = false,
    this.multiSelect = false,
    this.editable = false,
  });

  /// Tên field đầy đủ (có dấu chấm khi lồng) — đúng tên `form_fill` nhận.
  final String name;

  /// Một trong: text, checkbox, radio, combo, list, button, signature.
  final String type;

  /// Giá trị hiện tại theo kiểu engine trả (String/bool/List/null).
  final Object? value;

  /// Nhãn lựa chọn (export value) cho radio/combo/list.
  final List<String> options;

  /// Trang (1-based) của widget đầu tiên, null khi field không nằm trên trang.
  final int? page;

  /// Field chỉ-đọc: `form_fill` sẽ từ chối — UI không cho nhập.
  final bool readOnly;

  /// Field bắt buộc (cờ Required của PDF).
  final bool required;

  /// List nhiều lựa chọn (`multi_select` của engine) — `form_fill` nhận
  /// mảng chuỗi; list một lựa chọn nhận một chuỗi.
  final bool multiSelect;

  /// Combo cho gõ chữ ngoài danh sách (`editable` của engine).
  final bool editable;

  /// Giá trị hiện tại dạng chữ để hiện trong danh sách (checkbox → có/không,
  /// list nhiều lựa chọn → nối bằng dấu phẩy).
  String get displayValue {
    final v = value;
    if (v == null) return '';
    if (v is List) return v.join(', ');
    return '$v';
  }
}

/// Bóc JSON `form_fields` của engine:
/// `{count, fields:[{name,type,value,page,rect,rotation,read_only,required,
/// options:[{value,label}|string],…}]}`. Engine trả `options` hai dạng:
/// radio → mảng chuỗi export; combo/list → `[{value,label}]`. Thiếu trường
/// dùng dự phòng; không ném với JSON lạ.
List<DocEngineFormField> parseDocEngineFormFields(Object? json) {
  final rawFields = _asMap(json)['fields'];
  if (rawFields is! List) return const <DocEngineFormField>[];
  return [
    for (final raw in rawFields)
      () {
        final f = _asMap(raw);
        final name = (f['name'] ?? '').toString();
        return DocEngineFormField(
          name: name,
          type: (f['type'] ?? '').toString(),
          value: f['value'],
          options: _parseFieldOptions(f['options']),
          page: f['page'] is num ? (f['page'] as num).toInt() : null,
          readOnly: f['read_only'] == true,
          required: f['required'] == true,
          multiSelect: f['multi_select'] == true,
          editable: f['editable'] == true,
        );
      }(),
  ].where((field) => field.name.isNotEmpty).toList(growable: false);
}

List<String> _parseFieldOptions(Object? raw) {
  if (raw is! List) return const <String>[];
  return [
    for (final entry in raw)
      if (entry is Map)
        (entry['value'] ?? entry['label'] ?? '').toString()
      else
        '$entry',
  ].where((value) => value.isNotEmpty).toList(growable: false);
}

/// Văn bản trích của một trang (`text_extract`).
typedef DocEngineExtractedPage = ({int page, String text});

Map<String, Object?> _asMap(Object? raw) => raw is Map
    ? raw.map((k, v) => MapEntry(k.toString(), v))
    : const <String, Object?>{};

String? _asString(Object? raw) {
  if (raw == null) return null;
  final text = raw.toString().trim();
  return text.isEmpty ? null : text;
}

/// Cờ "có bước" từ giá trị engine trả: nhãn chuỗi khác rỗng (đúng dạng
/// `document.undo`/`redo` của engine) hoặc bool true.
bool _asFlag(Object? raw) {
  if (raw is bool) return raw;
  if (raw is String) return raw.trim().isNotEmpty;
  return raw != null;
}

int _asInt(Object? raw, [int fallback = 0]) =>
    raw is num ? raw.toInt() : int.tryParse('${raw ?? ''}') ?? fallback;

double _asDouble(Object? raw) => raw is num ? raw.toDouble() : 0;

/// Bóc JSON `doc_info` của Artefact (xem automation::info trong engine):
/// `{document:{name,pages,...}, title, author, pages:[{page,label,
/// width,height,rotation}]}`. Thiếu trường nào dùng dự phòng trường đó;
/// không ném với JSON lạ.
DocEngineInfo parseDocEngineInfo(Object? json) {
  final root = _asMap(json);
  final document = _asMap(root['document']);
  final rawPages = root['pages'];
  final pages = <DocEnginePageInfo>[];
  if (rawPages is List) {
    for (final raw in rawPages) {
      final p = _asMap(raw);
      final page = _asInt(p['page'], pages.length + 1);
      pages.add(
        DocEnginePageInfo(
          page: page,
          label: _asString(p['label']) ?? '$page',
          width: _asDouble(p['width']),
          height: _asDouble(p['height']),
          rotation: _asInt(p['rotation']),
        ),
      );
    }
  }
  final declared = _asInt(document['pages']);
  return DocEngineInfo(
    pageCount: pages.isNotEmpty ? pages.length : declared,
    title: _asString(root['title']),
    author: _asString(root['author']),
    name: _asString(document['name']),
    pages: pages,
    dirty: document['dirty'] == true,
    // Engine trả `undo`/`redo` là NHÃN của bước (chuỗi), không phải cờ
    // bool: `document.undo = "Rotate pages"` khi có bước, `null` khi
    // ngăn xếp rỗng. Nhận cả bool cho tương thích chỗ dựng tay.
    canUndo: _asFlag(document['undo']),
    canRedo: _asFlag(document['redo']),
    undoLabel: document['undo'] is String ? _asString(document['undo']) : null,
    redoLabel: document['redo'] is String ? _asString(document['redo']) : null,
  );
}

/// Bóc JSON `text_extract`: `{pages:[{page, text}]}`.
List<DocEngineExtractedPage> parseDocEngineExtract(Object? json) {
  final rawPages = _asMap(json)['pages'];
  if (rawPages is! List) return const <DocEngineExtractedPage>[];
  return [
    for (final raw in rawPages)
      (
        page: _asInt(_asMap(raw)['page']),
        text: _asMap(raw)['text']?.toString() ?? '',
      ),
  ];
}

/// Dịch vụ thông tin/văn bản tài liệu qua Document Engine.
class DocEngineToolsService {
  DocEngineToolsService(this._runner);

  final DocEngineToolRunner _runner;

  /// Thông tin tài liệu; null khi Document Engine vắng mặt.
  Future<DocEngineInfo?> fetchInfo(String path, {String? password}) async {
    final result = await _runner.runReadOnlyTool(
      path: path,
      password: password,
      tool: 'doc_info',
      argsFor: (doc) => {'doc': doc},
    );
    return result == null ? null : parseDocEngineInfo(result);
  }

  /// Văn bản của [pages] (1-based; null = toàn bộ tài liệu); null khi
  /// engine vắng mặt.
  Future<List<DocEngineExtractedPage>?> extractText(
    String path, {
    String? password,
    List<int>? pages,
  }) async {
    final result = await _runner.runReadOnlyTool(
      path: path,
      password: password,
      tool: 'text_extract',
      argsFor: (doc) => {
        'doc': doc,
        if (pages != null) 'pages': pages,
      },
    );
    return result == null ? null : parseDocEngineExtract(result);
  }

  /// Danh sách field biểu mẫu trong file (`form_fields`, chỉ-đọc, PLAN-065
  /// Phase 3 S2); null khi engine vắng mặt, danh sách rỗng khi file không
  /// có biểu mẫu.
  Future<List<DocEngineFormField>?> fetchFormFields(
    String path, {
    String? password,
  }) async {
    final result = await _runner.runReadOnlyTool(
      path: path,
      password: password,
      tool: 'form_fields',
      argsFor: (doc) => {'doc': doc},
    );
    return result == null ? null : parseDocEngineFormFields(result);
  }

  /// Danh sách ghi chú trong file (`comment_list`, gồm trả lời);
  /// null khi engine vắng mặt, danh sách rỗng khi file không có ghi chú.
  Future<List<DocComment>?> fetchComments(
    String path, {
    String? password,
  }) async {
    final result = await _runner.runReadOnlyTool(
      path: path,
      password: password,
      tool: 'comment_list',
      argsFor: (doc) => {'doc': doc},
    );
    return result == null ? null : parseDocEngineComments(result);
  }

  /// Ghép văn bản các trang thành một khối đọc/chép được, kèm đầu mục
  /// trang để người dùng đối chiếu với bản gốc.
  static String joinExtractedText(List<DocEngineExtractedPage> pages) {
    return pages
        .map((p) => '--- Trang ${p.page} ---\n${p.text.trim()}')
        .join('\n\n');
  }
}
