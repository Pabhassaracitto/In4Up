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
  });

  final int pageCount;
  final String? title;
  final String? author;

  /// Tài liệu trong phiên engine có thay đổi chưa lưu (từ
  /// `document.dirty` của engine) — sheet công cụ dùng để hiện/hiện
  /// nút lưu và hoàn tác.
  final bool dirty;

  /// Còn bước hoàn tác/làm lại trong ngăn xếp của engine
  /// (`document.undo`/`redo`).
  final bool canUndo;
  final bool canRedo;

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
    canUndo: document['undo'] == true,
    canRedo: document['redo'] == true,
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
