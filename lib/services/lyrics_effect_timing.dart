// lib/services/lyrics_effect_timing.dart
//
// THƯ-53 / LISTEN-LYRICS-EFFECTS-001 — đồng hồ của hiệu ứng lời, TÁCH THÀNH
// HÀM THUẦN (không Flutter, không I/O, không state) theo đúng khuôn
// `lib/services/lrc_time_parser.dart`.
//
// Vì sao phải tách: hiệu ứng đọc **vị trí phát thật** (player position) chứ
// không tự đếm giờ. Nhờ vậy pause giữ nguyên trạng thái, seek lùi/tiến và đổi
// tốc độ đều đúng, và không có "timestamp giả". Nhưng đúng/sai của phép tính
// đó không được chỉ nằm trong một State khó test: mọi mốc (dòng bắt đầu/kết
// thúc, tỉ lệ hội tụ/giữ/phân tán, trường hợp thiếu mốc) nằm ở đây và có test
// thuần Dart.
//
// Luật thời gian:
//   * Cửa sổ của một dòng = [mốc dòng, mốc dòng kế). Dòng cuối không có mốc
//     kế ⇒ dùng độ dài dự phòng, KHÔNG bịa thêm mốc vào dữ liệu LRC.
//   * Mốc trùng/ngược/không hợp lệ ⇒ `null` ⇒ widget hiện chữ thường.
//   * Cửa sổ quá ngắn (< `minWindowMs`) ⇒ `null`: không đủ chỗ cho ba pha.
//   * Ba pha: hội tụ → giữ → phân tán; mỗi pha có `progress` 0..1 riêng và
//     `overall` 0..1 cho cả dòng.
library;

import 'dart:math' as math;

import '../models/lyrics_effect_mode.dart';

/// Ba pha sống của một dòng có hiệu ứng.
enum LyricsEffectPhase { converge, hold, disperse }

/// Cửa sổ thời gian của MỘT dòng lời.
class LyricsEffectWindow {
  const LyricsEffectWindow({required this.start, required this.end});

  /// Mốc bắt đầu (chính là `LrcLine.timestamp`).
  final Duration start;

  /// Mốc kết thúc. Với dòng giữa là mốc dòng kế; dòng cuối là mốc dự phòng.
  final Duration end;

  Duration get duration => end - start;

  /// Hợp lệ khi có độ dài dương (mốc trùng/ngược = dữ liệu xấu).
  bool get isValid => duration > Duration.zero;

  /// Cửa sổ của một dòng, suy từ mốc dòng hiện tại và mốc dòng kế.
  ///
  /// [nextStart] là mốc dòng kế (null với dòng cuối). Không hợp lệ ⇒ `null`.
  static LyricsEffectWindow? fromLine({
    required Duration start,
    Duration? nextStart,
    Duration fallbackSpan = const Duration(seconds: 4),
    Duration maxSpan = const Duration(seconds: 10),
  }) {
    Duration end;
    if (nextStart != null && nextStart > start) {
      end = nextStart;
    } else if (nextStart != null) {
      // Mốc trùng hoặc lùi: dữ liệu LRC xấu ⇒ không đoán, không hiệu ứng.
      return null;
    } else {
      end = start + fallbackSpan;
    }
    if (end - start > maxSpan) end = start + maxSpan;
    if (end <= start) return null;
    return LyricsEffectWindow(start: start, end: end);
  }

  @override
  String toString() => 'LyricsEffectWindow($start → $end)';

  @override
  bool operator ==(Object other) =>
      other is LyricsEffectWindow && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);
}

/// Trạng thái của hiệu ứng tại MỘT thời điểm phát.
class LyricsEffectFrame {
  const LyricsEffectFrame({
    required this.phase,
    required this.progress,
    required this.overall,
    required this.textOpacity,
  });

  final LyricsEffectPhase phase;

  /// Tiến độ trong pha hiện tại, 0..1.
  final double progress;

  /// Tiến độ trong cả dòng, 0..1.
  final double overall;

  /// Độ đục của CHỮ (1 = đọc bình thường). Chỉ hạ trong pha hội tụ và không
  /// bao giờ xuống dưới [minTextOpacity] — chữ luôn là nguồn đọc chính, hạt
  /// chỉ là trang trí.
  final double textOpacity;

  static const double minTextOpacity = .55;

  /// Tính trạng thái tại [position] (vị trí phát thật).
  ///
  /// Trả `null` khi: cửa sổ null/không hợp lệ/quá ngắn, hoặc vị trí nằm
  /// ngoài cửa sổ (trước dòng, sau dòng, hoặc đã nhảy sang dòng khác).
  static LyricsEffectFrame? at({
    required Duration position,
    required LyricsEffectWindow? window,
    LyricsEffectBudget budget = LyricsEffectBudget.standard,
  }) {
    if (window == null || !window.isValid) return null;
    final totalMs = window.duration.inMilliseconds;
    if (totalMs < budget.minWindowMs) return null;

    final offsetMs = (position - window.start).inMilliseconds;
    if (offsetMs < 0 || offsetMs > totalMs) return null;

    // Ba pha co giãn theo độ dài dòng thật, không dùng hằng số tuyệt đối.
    final convergeMs =
        math.min(900, math.max(1, (totalMs * budget.convergeFraction).round()));
    final disperseMs =
        math.min(700, math.max(1, (totalMs * budget.disperseFraction).round()));
    final holdMs = totalMs - convergeMs - disperseMs;
    final safeHoldMs = holdMs < 1 ? 1 : holdMs;

    final overall = (offsetMs / totalMs).clamp(0.0, 1.0).toDouble();

    if (offsetMs < convergeMs) {
      final p = (offsetMs / convergeMs).clamp(0.0, 1.0).toDouble();
      return LyricsEffectFrame(
        phase: LyricsEffectPhase.converge,
        progress: p,
        overall: overall,
        textOpacity: minTextOpacity + (1 - minTextOpacity) * p,
      );
    }
    if (offsetMs < convergeMs + safeHoldMs) {
      return LyricsEffectFrame(
        phase: LyricsEffectPhase.hold,
        progress: ((offsetMs - convergeMs) / safeHoldMs)
            .clamp(0.0, 1.0)
            .toDouble(),
        overall: overall,
        textOpacity: 1,
      );
    }
    final p = ((offsetMs - convergeMs - safeHoldMs) / disperseMs)
        .clamp(0.0, 1.0)
        .toDouble();
    return LyricsEffectFrame(
      phase: LyricsEffectPhase.disperse,
      progress: p,
      overall: overall,
      textOpacity: 1,
    );
  }

  /// So sánh có dung sai: dùng để BỎ QUA việc vẽ lại khi khung hình không đổi
  /// (nguồn phát đứng yên ⇒ không notify ⇒ không tốn pin).
  bool sameAs(LyricsEffectFrame? other, {double epsilon = .0005}) {
    if (other == null) return false;
    return other.phase == phase &&
        (other.progress - progress).abs() < epsilon &&
        (other.overall - overall).abs() < epsilon &&
        (other.textOpacity - textOpacity).abs() < epsilon;
  }

  @override
  String toString() =>
      'LyricsEffectFrame($phase, progress=${progress.toStringAsFixed(3)}, '
      'overall=${overall.toStringAsFixed(3)})';
}
