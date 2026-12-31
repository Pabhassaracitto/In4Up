// lib/widgets/lyrics_effects/paragraph_point_sampler.dart
//
// THƯ-53 / LISTEN-LYRICS-EFFECTS-001 — lấy mẫu HÌNH CHỮ của dòng lời.
//
// Vì sao đọc thẳng `RenderParagraph` của chữ đang hiển thị thay vì tự dựng
// `TextPainter` với style chép tay: chữ trên màn hình đã được layout bằng
// font/ theme/ text scale/ hướng chữ/ bề rộng thật. Chép lại style là mở ra
// hai nguồn sự thật — lệch font family (DefaultTextStyle) hoặc lệch cách ngắt
// dòng ⇒ bụi vàng hội tụ vào chỗ không có chữ. Đọc đúng paragraph đang vẽ thì
// hình chữ khớp tuyệt đối, kể cả tiếng Việt có dấu, Pāḷi/combining, CJK, RTL.
//
// Ba luật hiệu năng (đúng thư 53):
//   1. Lấy mẫu NGOÀI vòng vẽ khung hình — gọi ở post-frame, không phải trong
//      `paint()`, và không đọc pixel mỗi frame.
//   2. Cache CÓ TRẦN theo nội dung + kích thước + hướng chữ + text scale +
//      bước lấy mẫu. Quá trần thì bỏ mục cũ nhất (LRU), không giữ vô hạn.
//   3. Trần số điểm = [maxPoints]; vượt thì lấy thưa đều bằng bước nhảy xác
//      định (cùng đầu vào ⇒ cùng điểm, nên hạt không nhảy giữa hai lần lấy).
//
// Fallback: trả `null` (nơi gọi hiện chữ thường đầy đủ) khi chữ rỗng quá dài,
// paragraph chưa layout, hoặc không lấy được ô chữ nào (script/font lạ, RTL
// không hỗ trợ…). KHÔNG đoán, KHÔNG cắt chữ im lặng.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

/// Sinh số giả ngẫu nhiên XÁC ĐỊNH (LCG) — không phụ thuộc `dart:math`
/// `Random()` để hai lần lấy mẫu cùng nội dung ra cùng điểm.
class _Lcg {
  _Lcg(this._state);

  int _state;

  double nextDouble() {
    _state = (_state * 1103515245 + 12345) & 0x7FFFFFFF;
    return _state / 0x7FFFFFFF;
  }

  /// Trong khoảng [-half, +half].
  double jitter(double half) => (nextDouble() * 2 - 1) * half;
}

/// Bộ lấy mẫu điểm trong hình chữ + cache có trần.
class ParagraphPointSampler {
  ParagraphPointSampler({this.cacheLimit = 8});

  /// Trần số mục cache. Mỗi mục là một danh sách điểm của một dòng.
  final int cacheLimit;

  final Map<String, List<Offset>> _cache = <String, List<Offset>>{};

  /// Số mục đang giữ — test dùng để chứng minh cache có trần.
  int get cacheSize => _cache.length;

  /// Khoá cache: nội dung + kích thước layout + hướng chữ + tham số lấy mẫu.
  /// text scale/ font đã nằm trong kết quả layout (kích thước + hình chữ), nên
  /// đổi cỡ chữ/ scale là đổi khoá.
  static String keyFor(
    RenderParagraph paragraph, {
    required double step,
    required int maxPoints,
    required int maxCharacters,
  }) {
    final plain = paragraph.text.toPlainText();
    final size = paragraph.size;
    return '${plain.length}:${plain.hashCode}:'
        '${size.width.toStringAsFixed(1)}x${size.height.toStringAsFixed(1)}:'
        '${paragraph.textDirection.name}:'
        '${step.toStringAsFixed(2)}:$maxPoints:$maxCharacters';
  }

  /// Trả danh sách điểm (toạ độ LOCAL của paragraph) hoặc `null` khi không hỗ
  /// trợ. Không bao giờ ném ra ngoài.
  List<Offset>? sample(
    RenderParagraph paragraph, {
    double step = 6.5,
    int maxPoints = 900,
    int maxCharacters = 320,
    int seed = 7,
  }) {
    if (maxPoints <= 0 || step <= 0) return null;
    if (!paragraph.hasSize || paragraph.size.isEmpty) return null;

    final key = keyFor(
      paragraph,
      step: step,
      maxPoints: maxPoints,
      maxCharacters: maxCharacters,
    );
    final cached = _cache.remove(key);
    if (cached != null) {
      _cache[key] = cached; // LRU: vừa dùng ⇒ đẩy về cuối
      return cached;
    }

    List<Offset>? points;
    try {
      points = _compute(
        paragraph,
        step: step,
        maxPoints: maxPoints,
        maxCharacters: maxCharacters,
        seed: seed,
      );
    } catch (_) {
      points = null; // font/engine lạ ⇒ chữ thường, không làm sập khung hình
    }
    if (points == null || points.isEmpty) return null;

    _cache[key] = points;
    while (_cache.length > math.max(1, cacheLimit)) {
      _cache.remove(_cache.keys.first);
    }
    return points;
  }

  /// Xoá cache (đổi lời/kích thước lớn, hoặc dispose) — giải phóng bộ nhớ.
  void clear() => _cache.clear();

  List<Offset>? _compute(
    RenderParagraph paragraph, {
    required double step,
    required int maxPoints,
    required int maxCharacters,
    required int seed,
  }) {
    final plain = paragraph.text.toPlainText();
    if (plain.trim().isEmpty) return null;
    // Dòng quá dài: hiện chữ thường còn hơn treo khung hình. Ngưỡng tính theo
    // KÝ TỰ của cả dòng đã ngắt — khớp với thứ người dùng nhìn thấy.
    if (plain.length > maxCharacters) return null;

    final rand = _Lcg(seed);
    final raw = <Offset>[];
    for (var i = 0; i < plain.length; i++) {
      final unit = plain.codeUnitAt(i);
      // Bỏ khoảng trắng/xuống dòng: hạt không cần đứng giữa khe chữ.
      if (unit == 0x20 ||
          unit == 0x09 ||
          unit == 0x0A ||
          unit == 0x0D ||
          unit == 0xA0 ||
          unit == 0x3000) {
        continue;
      }
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: i, extentOffset: i + 1),
        boxHeightStyle: ui.BoxHeightStyle.tight,
        boxWidthStyle: ui.BoxWidthStyle.tight,
      );
      for (final box in boxes) {
        final w = box.right - box.left;
        final h = box.bottom - box.top;
        // Ô rỗng = ký tự vô hình (dấu kết hợp, ZWJ, ký tự điều khiển).
        if (w <= 0 || h <= 0) continue;
        final nx = math.max(1, (w / step).round());
        final ny = math.max(1, (h / step).round());
        for (var ix = 0; ix < nx; ix++) {
          final cx = box.left + w * (ix + .5) / nx;
          for (var iy = 0; iy < ny; iy++) {
            final cy = box.top + h * (iy + .5) / ny;
            raw.add(Offset(
              cx + rand.jitter(step * .35),
              cy + rand.jitter(step * .35),
            ));
          }
        }
      }
    }
    if (raw.isEmpty) return null;

    // Trần hạt: lấy thưa đều, xác định (không `shuffle`).
    final stride = math.max(1, (raw.length / maxPoints).ceil());
    if (stride == 1) return List<Offset>.unmodifiable(raw);
    final out = <Offset>[];
    for (var i = 0; i < raw.length; i += stride) {
      out.add(raw[i]);
    }
    return List<Offset>.unmodifiable(out);
  }
}
