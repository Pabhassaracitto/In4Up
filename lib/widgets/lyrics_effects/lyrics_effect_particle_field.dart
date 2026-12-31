// lib/widgets/lyrics_effects/lyrics_effect_particle_field.dart
//
// THƯ-53 / LISTEN-LYRICS-EFFECTS-001 — "bầy hạt" của một dòng lời.
//
// Nguyên tắc (đúng thư 53, mục triển khai):
//   * Pool TÁI SỬ DỤNG: mọi mảng đệm (`Float32List`) cấp phát MỘT lần khi lấy
//     mẫu xong. Vòng vẽ khung hình chỉ ghi lại số vào đệm có sẵn — không cấp
//     phát từng frame, không tạo `Offset` cho từng hạt.
//   * Chuyển động là hàm CỦA VỊ TRÍ PHÁT (`LyricsEffectFrame`), không phải của
//     đồng hồ tự đếm ⇒ pause đứng yên, seek lùi/tiến nhảy đúng, đổi tốc độ
//     vẫn khớp, không có "phát lại sự kiện cũ".
//   * Hai nhóm (bucket) để vẽ 2 lần `drawRawPoints` thay vì gọi từng hạt.
//
// Hình học:
//   - converge: hạt bay từ vòng ngoài vào ĐÚNG điểm mẫu trên hình chữ; hạt có
//     độ trễ riêng nên bầy không dồn cục.
//   - hold: hạt lượn rất nhẹ quanh điểm mẫu (biên độ ~1–2 px, không nhấp nháy).
//   - disperse: hạt tỏa ra và trôi lên, mờ dần.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Offset, Size;

import '../../models/lyrics_effect_mode.dart';
import '../../services/lyrics_effect_timing.dart';

/// Bầy hạt của MỘT dòng lời: điểm đích = điểm mẫu trên hình chữ.
class LyricsEffectParticleField {
  LyricsEffectParticleField._({
    required this.mode,
    required this.count,
    required this.size,
    required Float32List targets,
    required Float32List seeds,
    required List<Float32List> buffers,
    required List<int> slots,
  })  : _targets = targets,
        _seeds = seeds,
        _buffers = buffers,
        _slots = slots;

  /// Số nhóm vẽ. 2 nhóm = 2 lệnh vẽ cho cả dòng, đủ để có hai cỡ hạt.
  static const int bucketCount = 2;

  /// Số số thực cho mỗi hạt trong đệm: điểm = (x, y); lá = (x1,y1,x2,y2).
  static int floatsPerParticle(LyricsEffectMode mode) =>
      mode == LyricsEffectMode.leafLetters ? 4 : 2;

  final LyricsEffectMode mode;

  /// Số hạt (đã bị chặn bởi ngân sách ở nơi lấy mẫu).
  final int count;

  /// Kích thước vùng chữ lúc lấy mẫu — dùng để tính bán kính bay vào.
  final Size size;

  final Float32List _targets; // 2 số/hạt
  final Float32List _seeds; // 6 số/hạt
  final List<Float32List> _buffers;
  final List<int> _slots;

  /// Đệm của một nhóm để vẽ; độ dài = [slotsFor] × [floatsPerParticle].
  Float32List bufferFor(int bucket) => _buffers[bucket];

  /// Số hạt trong một nhóm.
  int slotsFor(int bucket) => _slots[bucket];

  /// Dựng bầy hạt từ danh sách điểm mẫu. Trả `null` khi không đủ điểm.
  static LyricsEffectParticleField? fromTargets({
    required List<Offset> targets,
    required Size size,
    required LyricsEffectMode mode,
    required int maxParticles,
    int seed = 11,
  }) {
    if (!mode.isAnimated || targets.isEmpty) return null;
    if (size.width <= 0 || size.height <= 0) return null;

    final wanted = math.min(targets.length, math.max(0, maxParticles));
    if (wanted < 4) return null;

    // Lấy thưa đều khi số điểm mẫu vượt trần hạt — xác định, không ngẫu nhiên.
    final stride = math.max(1, (targets.length / wanted).ceil());
    final picked = <Offset>[];
    for (var i = 0; i < targets.length && picked.length < wanted; i += stride) {
      picked.add(targets[i]);
    }
    final count = picked.length;
    if (count < 4) return null;

    final targetArray = Float32List(count * 2);
    final seedArray = Float32List(count * 6);
    final slots = List<int>.filled(bucketCount, 0);
    for (var i = 0; i < count; i++) {
      slots[i % bucketCount] += 1;
    }
    final perParticle = floatsPerParticle(mode);
    final buffers = List<Float32List>.generate(
      bucketCount,
      (b) => Float32List(slots[b] * perParticle),
      growable: false,
    );

    // Sinh số xác định: cùng nội dung ⇒ cùng bầy hạt ⇒ không "nhảy" khi
    // widget dựng lại mà không đổi lời.
    var state = seed * 2654435761 & 0x7FFFFFFF;
    double next() {
      state = (state * 1103515245 + 12345) & 0x7FFFFFFF;
      return state / 0x7FFFFFFF;
    }

    final maxDim =
        math.max(size.width, size.height).clamp(24.0, 480.0).toDouble();
    final baseRadius = maxDim * (mode == LyricsEffectMode.leafLetters ? .62 : .5);

    for (var i = 0; i < count; i++) {
      targetArray[i * 2] = picked[i].dx;
      targetArray[i * 2 + 1] = picked[i].dy;
      final angle = next() * math.pi * 2;
      final radius = baseRadius * (.45 + .55 * next());
      // Trễ khởi hành: 0 … 0.45 ⇒ hạt tới không cùng lúc.
      final delay = next() * .45;
      final sizeFactor = next();
      final swayPhase = next() * math.pi * 2;
      final spin = (next() * 2 - 1);
      seedArray[i * 6] = angle;
      seedArray[i * 6 + 1] = radius;
      seedArray[i * 6 + 2] = delay;
      seedArray[i * 6 + 3] = sizeFactor;
      seedArray[i * 6 + 4] = swayPhase;
      seedArray[i * 6 + 5] = spin;
    }

    return LyricsEffectParticleField._(
      mode: mode,
      count: count,
      size: size,
      targets: targetArray,
      seeds: seedArray,
      buffers: buffers,
      slots: slots,
    );
  }

  /// Ghi vị trí hạt của [frame] vào các đệm. Không cấp phát.
  void writeFrame(LyricsEffectFrame frame) {
    final perParticle = floatsPerParticle(mode);
    final cursor = List<int>.filled(bucketCount, 0);
    for (var i = 0; i < count; i++) {
      final tx = _targets[i * 2].toDouble();
      final ty = _targets[i * 2 + 1].toDouble();
      final angle = _seeds[i * 6].toDouble();
      final radius = _seeds[i * 6 + 1].toDouble();
      final delay = _seeds[i * 6 + 2].toDouble();
      final sizeFactor = _seeds[i * 6 + 3].toDouble();
      final swayPhase = _seeds[i * 6 + 4].toDouble();
      final spin = _seeds[i * 6 + 5].toDouble();

      // Tiến độ riêng của hạt (đã trừ độ trễ). Hạt trễ 0.45 vẫn kịp về đích.
      final span = 1 - delay;
      final local = span <= 0
          ? 1.0
          : ((frame.progress - delay) / span).clamp(0.0, 1.0).toDouble();

      double x = tx;
      double y = ty;
      double rotation = angle;
      switch (frame.phase) {
        case LyricsEffectPhase.converge:
          final eased = 1 - math.pow(1 - local, 3).toDouble();
          final remaining = 1 - eased;
          final sway = math.sin(swayPhase + frame.overall * math.pi * 2);
          x = tx + math.cos(angle) * radius * remaining + sway * 2.4 * remaining;
          y = ty +
              math.sin(angle) * radius * remaining -
              (10 + 14 * sizeFactor) * remaining;
          rotation = angle + spin * remaining * 3.4;
        case LyricsEffectPhase.hold:
          final orbit = 1.1 + 1.4 * sizeFactor;
          final t = swayPhase + frame.overall * math.pi * 2;
          x = tx + math.cos(t) * orbit;
          y = ty + math.sin(t) * orbit;
          rotation = angle + t * spin;
        case LyricsEffectPhase.disperse:
          final eased = math.pow(local, 1.6).toDouble();
          x = tx + math.cos(angle) * radius * .85 * eased;
          y = ty + math.sin(angle) * radius * .85 * eased - 18 * eased;
          rotation = angle + spin * (1 + eased * 5);
      }

      final bucket = i % bucketCount;
      final buffer = _buffers[bucket];
      var cursorIndex = cursor[bucket];
      if (perParticle == 2) {
        buffer[cursorIndex] = x;
        buffer[cursorIndex + 1] = y;
      } else {
        // Lá = một đoạn ngắn xoay theo `rotation`; vẽ bằng PointMode.lines.
        final length = 3.2 + 2.6 * sizeFactor;
        buffer[cursorIndex] = x;
        buffer[cursorIndex + 1] = y;
        buffer[cursorIndex + 2] = x + math.cos(rotation) * length;
        buffer[cursorIndex + 3] = y + math.sin(rotation) * length;
      }
      cursor[bucket] = cursorIndex + perParticle;
    }
  }

  /// Độ đục chung của bầy hạt tại [frame] (0..1).
  static double alphaFor(LyricsEffectFrame frame) => switch (frame.phase) {
        LyricsEffectPhase.converge => .2 + .8 * frame.progress,
        LyricsEffectPhase.hold => .92,
        LyricsEffectPhase.disperse => 1 - frame.progress,
      };

  /// Vị trí của hạt thứ [index] tại [frame] — dùng cho test thuần logic, KHÔNG
  /// dùng trong vòng vẽ (vòng vẽ đi qua [writeFrame] để không cấp phát).
  Offset positionOf(int index, LyricsEffectFrame frame) {
    if (index < 0 || index >= count) return Offset.zero;
    // Tính lại bằng đúng công thức của writeFrame nhưng không ghi đệm.
    final scratch = List<Float32List>.generate(
      bucketCount,
      (b) => Float32List(slotsFor(b) * floatsPerParticle(mode)),
      growable: false,
    );
    final saved = List<Float32List>.of(_buffers);
    for (var b = 0; b < bucketCount; b++) {
      _buffers[b] = scratch[b];
    }
    writeFrame(frame);
    final bucket = index % bucketCount;
    final slot = index ~/ bucketCount;
    final perParticle = floatsPerParticle(mode);
    final offset = Offset(
      scratch[bucket][slot * perParticle],
      scratch[bucket][slot * perParticle + 1],
    );
    for (var b = 0; b < bucketCount; b++) {
      _buffers[b] = saved[b];
    }
    return offset;
  }

  /// Điểm đích của hạt thứ [index].
  Offset targetOf(int index) {
    if (index < 0 || index >= count) return Offset.zero;
    return Offset(_targets[index * 2], _targets[index * 2 + 1]);
  }

  /// Giải phóng đệm (gọi khi bỏ bầy hạt).
  void dispose() {
    for (var b = 0; b < bucketCount; b++) {
      _buffers[b] = Float32List(0);
    }
    _slots.fillRange(0, _slots.length, 0);
  }
}
