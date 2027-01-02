// lib/features/great_library/services/doc_engine_check_service.dart
//
// PLAN-065 Phase 3 lát S5 — hai tiện ích KIỂM TRA CHỈ-ĐỌC trên Document
// Engine, đi đúng schema thật tại rev ghim
// (engine/crates/automation/src/tools.rs + a11y.rs):
//
//   * accessibility_check : args {doc, rules?, categories?, all?, pages?}
//     → {passed, failed, manual, skipped,
//        results:[{rule, name, category, status, findings:[{page, message, …}]}]}
//   * pdfa_verify          : args {doc, level?: "2b"|"3b"}
//     → {level, compliant, issues:[{clause, message, page, fixable}],
//        declared:{…}}
//   * doc_compare          : args {doc (mới), other (cũ), limit?, visual?}
//     → {identical, replaced, inserted, deleted, old_words, new_words,
//        changes:[{kind, old:{text,page,rects}, new:{text,page,rects}}],
//        visual:[…]}
//     Cần HAI tài liệu mở cùng phiên (runReadOnlyToolWithOther), nên
//     so sánh dùng thêm doc_info cho file gốc để báo lệch số trang.
//
// Không tự dựng tiêu chí hay diff engine riêng: mọi con số/trang khác biệt
// đều lấy từ kết quả tool engine. Không mở đường ghi, không làm bẩn phiên;
// runner mở phiên riêng trên file ĐÃ LƯU (mọi path tuyệt đối) rồi đóng.
//
// Kỷ luật vắng mặt: engine chưa cài ⇒ trả null. Lỗi engine được ném nguyên
// DocEngineException để tầng sheet phân loại.

import 'doc_engine_info_service.dart';
import 'doc_engine_tool_runner.dart';

/// Một quy tắc trong báo cáo `accessibility_check` (32 quy tắc / 7 nhóm).
class DocEngineAccessibilityItem {
  const DocEngineAccessibilityItem({
    required this.rule,
    required this.category,
    required this.status,
    this.name,
    this.messages = const <String>[],
    this.pages = const <int>[],
  });

  final String rule;
  final String category;
  /// `passed` | `failed` | `manual` | `skipped` (nguyên văn engine).
  final String status;
  final String? name;
  final List<String> messages;
  final List<int> pages;
}

class DocEngineAccessibilityReport {
  const DocEngineAccessibilityReport({
    required this.passed,
    required this.failed,
    required this.manual,
    required this.skipped,
    required this.items,
  });

  final int passed;
  final int failed;
  final int manual;
  final int skipped;
  final List<DocEngineAccessibilityItem> items;
}

/// Một vi phạm `pdfa_verify` (mã điều khoản ISO 19005 + thông điệp engine).
class DocEnginePdfaIssue {
  const DocEnginePdfaIssue({
    required this.clause,
    required this.message,
    this.page,
    this.fixable = false,
  });

  final String clause;
  final String message;
  final int? page;
  final bool fixable;
}

class DocEnginePdfaReport {
  const DocEnginePdfaReport({
    required this.level,
    required this.compliant,
    required this.issues,
  });

  final String level;
  final bool compliant;
  final List<DocEnginePdfaIssue> issues;
}

class DocEngineCheckReport {
  const DocEngineCheckReport({
    required this.accessibility,
    required this.pdfa,
  });

  final DocEngineAccessibilityReport accessibility;
  final DocEnginePdfaReport pdfa;
}

/// Tóm tắt tối thiểu `doc_compare` + lệch số trang từ `doc_info`: chỉ
/// đếm theo tool, không dựng lại nội dung diff.
class DocEngineCompareReport {
  const DocEngineCompareReport({
    required this.identical,
    required this.replaced,
    required this.inserted,
    required this.deleted,
    required this.oldWords,
    required this.newWords,
    required this.changedPages,
    required this.currentPageCount,
    required this.otherPageCount,
  });

  final bool identical;
  final int replaced;
  final int inserted;
  final int deleted;
  final int oldWords;
  final int newWords;
  /// Các trang 1-based có khác biệt văn bản do `doc_compare` báo.
  final List<int> changedPages;
  final int currentPageCount;
  final int otherPageCount;

  bool get pagesDiffer => currentPageCount != otherPageCount;
}

Map<String, Object?> _asMap(Object? raw) => raw is Map
    ? raw.map((k, v) => MapEntry(k.toString(), v))
    : const <String, Object?>{};

int _asInt(Object? raw, [int fallback = 0]) =>
    raw is num ? raw.toInt() : int.tryParse('${raw ?? ''}') ?? fallback;

String _asString(Object? raw) => raw?.toString() ?? '';

int? _asNullableInt(Object? raw) => raw is num
    ? raw.toInt()
    : raw == null
        ? null
        : int.tryParse('$raw');

/// Bóc JSON `accessibility_check` — thiếu trường dùng dự phòng, không ném
/// với JSON lạ.
DocEngineAccessibilityReport parseAccessibilityCheck(Object? json) {
  final root = _asMap(json);
  final rawResults = root['results'];
  final items = <DocEngineAccessibilityItem>[];
  if (rawResults is List) {
    for (final raw in rawResults) {
      final r = _asMap(raw);
      final rawFindings = r['findings'];
      final messages = <String>[];
      final pages = <int>{};
      if (rawFindings is List) {
        for (final rawFinding in rawFindings) {
          final f = _asMap(rawFinding);
          final message = _asString(f['message']).trim();
          if (message.isNotEmpty) messages.add(message);
          final page = _asNullableInt(f['page']);
          if (page != null && page > 0) pages.add(page);
        }
      }
      items.add(
        DocEngineAccessibilityItem(
          rule: _asString(r['rule']),
          name: _asString(r['name']).isEmpty ? null : _asString(r['name']),
          category: _asString(r['category']),
          status: _asString(r['status']),
          messages: messages,
          pages: pages.toList()..sort(),
        ),
      );
    }
  }
  return DocEngineAccessibilityReport(
    passed: _asInt(root['passed']),
    failed: _asInt(root['failed']),
    manual: _asInt(root['manual']),
    skipped: _asInt(root['skipped']),
    items: items,
  );
}

/// Bóc JSON `pdfa_verify`.
DocEnginePdfaReport parsePdfaVerify(Object? json) {
  final root = _asMap(json);
  final rawIssues = root['issues'];
  final issues = <DocEnginePdfaIssue>[];
  if (rawIssues is List) {
    for (final raw in rawIssues) {
      final i = _asMap(raw);
      issues.add(
        DocEnginePdfaIssue(
          clause: _asString(i['clause']),
          message: _asString(i['message']),
          page: _asNullableInt(i['page']),
          fixable: i['fixable'] == true,
        ),
      );
    }
  }
  return DocEnginePdfaReport(
    level: _asString(root['level']).isEmpty ? '2b' : _asString(root['level']),
    compliant: root['compliant'] == true,
    issues: issues,
  );
}

/// Bóc JSON `doc_compare` ở mức nghèo dữ liệu nhất: số đếm + các trang có
/// văn bản đổi (không giữ rect hay nội dung old/new).
DocEngineCompareReport parseDocCompare(
  Object? json, {
  required int currentPageCount,
  required int otherPageCount,
}) {
  final root = _asMap(json);
  final rawChanges = root['changes'];
  final pages = <int>{};
  if (rawChanges is List) {
    for (final raw in rawChanges) {
      final ch = _asMap(raw);
      // Với thêm/xoá thuần, phía trống mang trang láng giềng; chỉ lấy
      // trang của phía có chữ để không báo nhiễu trang không đổi.
      final oldSide = _asMap(ch['old']);
      final newSide = _asMap(ch['new']);
      if (_asString(oldSide['text']).trim().isNotEmpty) {
        final p = _asNullableInt(oldSide['page']);
        if (p != null && p > 0) pages.add(p);
      }
      if (_asString(newSide['text']).trim().isNotEmpty) {
        final p = _asNullableInt(newSide['page']);
        if (p != null && p > 0) pages.add(p);
      }
    }
  }
  return DocEngineCompareReport(
    identical: root['identical'] == true,
    replaced: _asInt(root['replaced']),
    inserted: _asInt(root['inserted']),
    deleted: _asInt(root['deleted']),
    oldWords: _asInt(root['old_words']),
    newWords: _asInt(root['new_words']),
    changedPages: pages.toList()..sort(),
    currentPageCount: currentPageCount,
    otherPageCount: otherPageCount,
  );
}

/// Diễn giải ngắn bằng tiếng Việt cho từng `rule` của `accessibility_check`
/// (32 id theo `crates/a11y/src/lib.rs` của engine). Đây là literal UI,
/// đăng ký ở cả hai file i18n; KHÔNG thêm tiêu chí mới ngoài engine.
const Map<String, String> kDocEngineAccessibilityRuleHints = <String, String>{
  'permission-flag': 'Cho phép công cụ hỗ trợ đọc nội dung',
  'image-only': 'Không phải PDF chỉ có ảnh (cần lớp chữ/OCR)',
  'tagged-pdf': 'Tài liệu có thẻ cấu trúc (tagged PDF)',
  'logical-reading-order': 'Thứ tự đọc logic theo cấu trúc',
  'primary-language': 'Đã khai báo ngôn ngữ chính của văn bản',
  'title': 'Có tiêu đề tài liệu rõ ràng',
  'bookmarks': 'Tài liệu dài có bookmark điều hướng',
  'color-contrast': 'Độ tương phản màu chữ đủ rõ',
  'tagged-content': 'Mọi nội dung trên trang đều có thẻ',
  'tagged-annotations': 'Mọi ghi chú và liên kết đều có thẻ',
  'tab-order': 'Thứ tự tab khớp thứ tự cấu trúc',
  'character-encoding': 'Font ánh xạ ký tự Unicode đáng tin',
  'tagged-multimedia': 'Đối tượng đa phương tiện có thẻ',
  'screen-flicker': 'Không gây nhấp nháy màn hình',
  'scripts': 'Không có script cản trở công cụ hỗ trợ',
  'timed-responses': 'Không yêu cầu phản hồi có thời hạn',
  'navigation-links': 'Liên kết điều hướng không lặp lại',
  'tagged-form-fields': 'Trường biểu mẫu có thẻ',
  'field-descriptions': 'Trường biểu mẫu có mô tả hướng dẫn',
  'figures-alt-text': 'Hình ảnh có văn bản thay thế',
  'nested-alt-text': 'Không có văn bản thay thế lồng nhau bị bỏ qua',
  'alt-text-associated': 'Văn bản thay thế gắn với nội dung thật',
  'alt-text-hides-annotation': 'Văn bản thay thế không che liên kết hoặc trường',
  'other-elements-alt-text': 'Công thức và phần tử phi văn bản có văn bản thay thế',
  'table-rows': 'Hàng bảng nằm đúng trong bảng',
  'table-cells': 'Ô bảng nằm đúng trong một hàng',
  'table-headers': 'Bảng có ô tiêu đề',
  'table-regularity': 'Số cột và số hàng trong bảng đều đặn',
  'table-summary': 'Bảng có phần tóm tắt',
  'list-items': 'Mục danh sách nằm đúng trong danh sách',
  'lbl-lbody': 'Nhãn và nội dung mục nằm trong mục danh sách',
  'heading-nesting': 'Cấp tiêu đề không bỏ qua cấp trung gian',
};

/// Nhãn tiếng Việt cho 7 nhóm của `accessibility_check`.
const Map<String, String> kDocEngineAccessibilityCategoryLabels =
    <String, String>{
  'document': 'Tài liệu',
  'page_content': 'Nội dung trang',
  'forms': 'Biểu mẫu',
  'alternate_text': 'Văn bản thay thế',
  'tables': 'Bảng',
  'lists': 'Danh sách',
  'headings': 'Tiêu đề phân cấp',
};

/// Nhãn tiếng Việt cho 4 trạng thái của một quy tắc.
const Map<String, String> kDocEngineAccessibilityStatusLabels =
    <String, String>{
  'passed': 'Đạt',
  'failed': 'Lỗi',
  'manual': 'Cần rà soát',
  'skipped': 'Bỏ qua',
};

/// Dịch vụ kiểm tra/PDF-A/so sánh chỉ-đọc qua [DocEngineToolRunner].
class DocEngineCheckService {
  DocEngineCheckService(this._runner);

  final DocEngineToolRunner _runner;

  /// Chạy `accessibility_check` + `pdfa_verify` (mức 2b) trên bản đã lưu
  /// tại [path] TUYỆT ĐỐI. Trả null khi engine vắng mặt.
  Future<DocEngineCheckReport?> check(
    String path, {
    String? password,
  }) async {
    final accessibility = await _runner.runReadOnlyTool(
      path: path,
      password: password,
      tool: 'accessibility_check',
      argsFor: (doc) => {'doc': doc},
    );
    if (accessibility == null) return null;
    final pdfa = await _runner.runReadOnlyTool(
      path: path,
      password: password,
      tool: 'pdfa_verify',
      argsFor: (doc) => {'doc': doc, 'level': '2b'},
    );
    if (pdfa == null) return null;
    return DocEngineCheckReport(
      accessibility: parseAccessibilityCheck(accessibility),
      pdfa: parsePdfaVerify(pdfa),
    );
  }

  /// So sánh bản đã lưu tại [path] (mới, TUYỆT ĐỐI) với file gốc
  /// [otherPath] (cũ, TUYỆT ĐỐI) bằng `doc_compare`, không nhận tuỳ chọn
  /// `visual`/`limit` để giữ đúng mức nghèo dữ liệu nhất của schema.
  /// [currentPageCount] lấy từ `doc_info` của bản hiện tại, [otherPageCount]
  /// đo bằng `doc_info` trên [otherPath]. Trả null khi engine vắng mặt.
  Future<DocEngineCompareReport?> compare({
    required String path,
    String? password,
    required String otherPath,
    String? otherPassword,
    required int currentPageCount,
  }) async {
    final otherInfo = await _runner.runReadOnlyTool(
      path: otherPath,
      password: otherPassword,
      tool: 'doc_info',
      argsFor: (doc) => {'doc': doc},
    );
    if (otherInfo == null) return null;
    final raw = await _runner.runReadOnlyToolWithOther(
      path: path,
      password: password,
      otherPath: otherPath,
      otherPassword: otherPassword,
      tool: 'doc_compare',
      argsFor: (doc, other) => {'doc': doc, 'other': other},
    );
    if (raw == null) return null;
    return parseDocCompare(
      raw,
      currentPageCount: currentPageCount,
      otherPageCount: parseDocEngineInfo(otherInfo).pageCount,
    );
  }
}
