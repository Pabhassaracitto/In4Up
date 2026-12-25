// lib/features/grammar/services/sentence_joiner.dart
//
// READ-GRAM-001 P2 — ghép câu VẮT DÒNG.
//
// ── Vì sao cần ────────────────────────────────────────────────────────────
// Tab Đọc làm việc theo DÒNG (`TextItem`), nhưng một câu văn có thể bị ngắt
// giữa hai dòng. Nếu phân tích từng dòng riêng lẻ thì nửa câu ở dòng trên bị
// coi là "câu cụt" ⇒ thì/thể/công thức S+V đều sai.
//
// ── Ràng buộc CỨNG (owner chốt 2026-09-24 §10.2) ─────────────────────────
// Ghép ở tầng PHÂN TÍCH, **KHÔNG đổi `TextItem`** và **KHÔNG đổi schema** dữ
// liệu. Vì vậy joiner này dùng **side-table**: một bảng phụ nói "dòng i nằm
// trong câu nào", hoàn toàn nằm ngoài dữ liệu gốc. Xoá joiner đi thì app vẫn
// chạy y như trước — đó là tiêu chí để biết mình không xâm lấn schema.
//
// ── Cách quyết định "câu vắt dòng" ────────────────────────────────────────
// Chỉ dựa vào dấu hiệu QUAN SÁT ĐƯỢC ở cuối/đầu dòng, không đoán nội dung:
//   1. Dòng trước KHÔNG kết thúc bằng dấu kết câu ⇒ còn tiếp.
//   2. Dòng sau BẮT ĐẦU bằng chữ thường ⇒ là phần nối tiếp.
// Cả hai cùng đúng mới ghép. Precision-first: thà KHÔNG ghép (kết quả như cũ)
// còn hơn ghép sai (làm sai cả câu).

import 'dart:collection';

/// Kết quả ghép cho MỘT dòng.
class SentenceRun {
  /// Chỉ số các dòng tạo nên câu này, theo thứ tự đọc.
  ///
  /// Nếu độ dài = 1 thì câu không vắt dòng (trường hợp phổ biến nhất).
  final List<int> lineIndices;

  /// Văn bản đã ghép (các dòng nối bằng đúng một dấu cách).
  final String text;

  /// Vị trí của dòng đang xét TRONG [lineIndices] (0-based).
  final int indexInRun;

  /// Độ dài từng dòng (đã trim) — dùng để quy đổi toạ độ anchor.
  final List<int> lineLengths;

  const SentenceRun({
    required this.lineIndices,
    required this.text,
    required this.indexInRun,
    required this.lineLengths,
  });

  /// Câu có vắt qua nhiều dòng không.
  bool get spansMultipleLines => lineIndices.length > 1;

  /// Quy đổi `[anchorStart, anchorEnd)` của dòng đang xét sang toạ độ trong
  /// [text] đã ghép — để gọi `SentenceStructureService.analyzeLine`.
  ///
  /// Trả `null` nếu toạ độ đầu vào không hợp lệ với [lineLengths] của dòng
  /// đang xét.
  ({int start, int end})? mapAnchor(int anchorStart, int anchorEnd) {
    if (indexInRun < 0 || indexInRun >= lineLengths.length) return null;
    final doDaiDong = lineLengths[indexInRun];
    if (anchorStart < 0 || anchorEnd < anchorStart || anchorEnd > doDaiDong) {
      return null;
    }
    var offset = 0;
    for (var i = 0; i < indexInRun; i++) {
      offset += lineLengths[i] + 1; // +1 cho dấu cách nối
    }
    return (start: offset + anchorStart, end: offset + anchorEnd);
  }
}

/// Bảng phụ ghép câu vắt dòng — **không** chạm vào `TextItem`.
class SentenceJoiner {
  const SentenceJoiner();

  /// Dấu kết câu được phép xuất hiện ở CUỐI dòng.
  static const Set<String> _ketCau = {
    '.', '!', '?', '…', ':', ';', '"', '”', "'", '’', ')', ']', '}', '»',
  };

  /// Ký tự mở đầu một mục mới (bullet / số thứ tự) ⇒ KHÔNG ghép.
  static final RegExp _moDauMuc = RegExp(r'^(\d+[.)]\s|[-*•–—]\s)');

  /// Chữ cái Latin có dấu (tiếng Việt) vẫn là "chữ thường" khi so sánh.
  static bool _laChuThuong(String c) =>
      c == c.toLowerCase() && c != c.toUpperCase();

  /// Dòng có phải "còn tiếp" không (không kết thúc bằng dấu kết câu).
  static bool conTiep(String line) {
    final t = line.trim();
    if (t.isEmpty) return false;
    if (_moDauMuc.hasMatch(t)) return false; // dòng mở đầu mục luôn trọn ý
    return !_ketCau.contains(t[t.length - 1]);
  }

  /// Dòng có phải "phần nối tiếp" không (bắt đầu bằng chữ thường).
  static bool laPhanNoiTiep(String line) {
    final t = line.trim();
    if (t.isEmpty) return false;
    if (_moDauMuc.hasMatch(t)) return false;
    return _laChuThuong(t[0]);
  }

  /// Hai dòng [truoc] và [sau] có tạo thành một câu vắt dòng không.
  static bool noiDuoc(String truoc, String sau) =>
      conTiep(truoc) && laPhanNoiTiep(sau);

  /// Ghép cho dòng [index] trong [lines].
  ///
  /// Luôn trả về một [SentenceRun]; nếu không ghép được thì run chỉ chứa đúng
  /// dòng [index] (hành vi y như trước khi có joiner).
  SentenceRun runFor(List<String> lines, int index) {
    if (lines.isEmpty) {
      return const SentenceRun(
        lineIndices: <int>[],
        text: '',
        indexInRun: 0,
        lineLengths: <int>[],
      );
    }
    final i = index.clamp(0, lines.length - 1);

    // Lùi về ĐẦU câu.
    var start = i;
    while (start > 0 && noiDuoc(lines[start - 1], lines[start])) {
      start--;
    }
    // Tiến tới CUỐI câu.
    var end = i;
    while (end < lines.length - 1 && noiDuoc(lines[end], lines[end + 1])) {
      end++;
    }

    final chiSo = <int>[for (var k = start; k <= end; k++) k];
    final daTrim = <String>[for (final k in chiSo) lines[k].trim()];
    return SentenceRun(
      lineIndices: chiSo,
      text: daTrim.join(' '),
      indexInRun: i - start,
      lineLengths: <int>[for (final s in daTrim) s.length],
    );
  }

  /// Toàn bộ side-table cho [lines]: mỗi dòng → run của nó.
  ///
  /// Dùng khi vẽ nhãn cho CẢ văn bản để không tính lại việc ghép từng dòng.
  UnmodifiableMapView<int, SentenceRun> buildTable(List<String> lines) {
    final bang = <int, SentenceRun>{};
    var i = 0;
    while (i < lines.length) {
      final run = runFor(lines, i);
      if (run.lineIndices.isEmpty) break;
      final daTrim = <String>[
        for (final k in run.lineIndices) lines[k].trim(),
      ];
      final doDai = <int>[for (final s in daTrim) s.length];
      final text = daTrim.join(' ');
      for (var vitri = 0; vitri < run.lineIndices.length; vitri++) {
        bang[run.lineIndices[vitri]] = SentenceRun(
          lineIndices: run.lineIndices,
          text: text,
          indexInRun: vitri,
          lineLengths: doDai,
        );
      }
      i = run.lineIndices.last + 1;
    }
    return UnmodifiableMapView(bang);
  }
}
