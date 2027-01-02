// lib/services/lyrics_center_seek.dart
//
// THƯ-53 (HUB rà 2027-01-02): "đường seek giữa" — người dùng cuộn lời tới một
// dòng, dòng nằm ngang ĐƯỜNG GIỮA khung nhìn là dòng sẽ được phát.
//
// Nguyên tắc (thư 53 + HUB):
//   • Chỉ đọc mốc THẬT của LRC. Không nội suy, không đoán mốc cho dòng thiếu.
//   • Dòng cao hơn khung nhìn (bị cắt) là hợp lệ: nó "chứa" đường giữa.
//   • Mốc trùng nhau ⇒ chuẩn hoá về mốc ĐẦU của cụm trùng (kết quả không phụ
//     thuộc việc người dùng trúng dòng nào trong cụm).
//   • Không tự seek khi cuộn: hàm này chỉ TÍNH, không có tác dụng phụ.
//
// Tách khỏi widget để test được bằng số thuần (không cần dựng danh sách cuộn).

import 'package:in4up_stt/stt_lrc_converter.dart';

/// Một dòng đang nhìn thấy trong danh sách lời, theo toạ độ chuẩn hoá 0..1
/// (`leading` = mép trên, `trailing` = mép dưới so với khung nhìn).
///
/// `ScrollablePositionedList` trả đúng hai mép này trong `ItemPosition`, nên
/// widget chỉ cần chuyển sang kiểu này — không đo lại, không ước lượng.
class VisibleLyricEdge {
  const VisibleLyricEdge({
    required this.index,
    required this.leading,
    required this.trailing,
  });

  final int index;
  final double leading;
  final double trailing;

  bool get isValid =>
      index >= 0 && leading.isFinite && trailing.isFinite && trailing >= leading;

  bool contains(double target) => leading <= target && trailing >= target;

  double get span => trailing - leading;

  /// Khoảng cách ngắn nhất từ đường [target] tới dòng này (0 nếu chứa).
  double distanceTo(double target) {
    if (contains(target)) return 0;
    if (leading > target) return leading - target;
    return target - trailing;
  }
}

class LyricsCenterSeek {
  /// Đường giữa khung nhìn (0.5 = chính giữa).
  static const double centerTarget = .5;

  /// Dòng gần đường giữa nhất; `null` khi không có dòng nào dùng được.
  ///
  /// Hoà điểm được phá theo thứ tự xác định (không phụ thuộc thứ tự duyệt):
  ///   1. dòng CHỨA đường giữa, ưu tiên dòng có span NHỎ hơn (dòng thường
  ///      thắng dòng cao bị cắt ngang cả khung nhìn);
  ///   2. khoảng cách tới đường giữa;
  ///   3. mép gần đường giữa hơn;
  ///   4. index LỚN hơn (dòng phía sau — "cái đang tới"), để kết quả ổn định.
  static int? nearestIndex(
    Iterable<VisibleLyricEdge> edges, {
    double target = centerTarget,
  }) {
    final valid = edges.where((e) => e.isValid).toList(growable: false);
    if (valid.isEmpty) return null;

    /// Khoảng cách từ đường giữa tới mép GẦN hơn của dòng.
    double nearEdge(VisibleLyricEdge e) {
      final toLeading = (e.leading - target).abs();
      final toTrailing = (e.trailing - target).abs();
      return toLeading <= toTrailing ? toLeading : toTrailing;
    }

    int compare(VisibleLyricEdge a, VisibleLyricEdge b) {
      final aContains = a.contains(target);
      final bContains = b.contains(target);
      if (aContains != bContains) return aContains ? -1 : 1;
      if (aContains && bContains) {
        final bySpan = a.span.compareTo(b.span);
        if (bySpan != 0) return bySpan;
      }
      final byDistance = a.distanceTo(target).compareTo(b.distanceTo(target));
      if (byDistance != 0) return byDistance;
      final byNear = nearEdge(a).compareTo(nearEdge(b));
      if (byNear != 0) return byNear;
      return b.index.compareTo(a.index);
    }

    valid.sort(compare);
    return valid.first.index;
  }

  /// Mốc phát cho dòng [index], hoặc `null` nếu KHÔNG được seek.
  ///
  /// `Duration.zero` là mốc **HỢP LỆ**: LRC `[00:00.00]` nghĩa là bài bắt đầu
  /// ngay — HUB rà 2027-01-02 (lần 3) chỉ ra việc cấm mọi mốc 0 là sai, vì nó
  /// chặn seek về đầu bài.
  ///
  /// `LrcLine.timestamp` là **non-nullable** nên model hiện KHÔNG phân biệt
  /// được "dòng không có mốc" với "mốc 0 thật". Chọn tôn trọng mốc 0 thật
  /// (không bịa mốc) và chỉ từ chối mốc **âm** — dấu hiệu dữ liệu hỏng.
  /// Muốn phân biệt triệt để phải thêm provenance vào `LrcLine` (gói
  /// `in4up_stt`), việc đó cần HUB duyệt vì đổi hợp đồng dùng chung.
  ///
  /// Mốc trùng: trả mốc của dòng ĐẦU trong cụm trùng — seek tất định.
  static Duration? seekTargetFor(List<LrcLine> lines, int? index) {
    if (index == null || index < 0 || index >= lines.length) return null;
    final timestamp = lines[_runStart(lines, index)].timestamp;
    if (timestamp < Duration.zero) return null;
    return timestamp;
  }

  /// Dòng đầu tiên của cụm có cùng mốc với [index].
  static int _runStart(List<LrcLine> lines, int index) {
    var start = index;
    while (start > 0 && lines[start - 1].timestamp == lines[index].timestamp) {
      start--;
    }
    return start;
  }
}
