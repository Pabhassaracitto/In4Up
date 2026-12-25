// lib/features/mascot/lipsync/domain/coarticulator.dart
//
// LS-P0-1 — Bộ làm mượt coarticulation (V6 §5.2, PLAN-062 D1). File THUẦN Dart.
//
// Luật bắt buộc: các phụ âm đóng/chạm rõ (`PP`, `FF`, `TH`) có thời lượng giữ
// tối thiểu 60 ms (mượn từ nguyên âm lân cận) để không bao giờ bị nuốt giữa
// 2 frame ở 30 FPS (1 frame ≈ 33 ms).
//
// Chiến lược mượn (giữ tổng thời lượng, giữ đơn điệu):
//   1. Ưu tiên mượn từ event KẾ không-cần-giữ (môi chuẩn bị sớm — coarticulation
//      nhìn trước; mượn từ nguyên âm lân cận theo V6).
//   2. Rồi mượn từ event TRƯỚC không-cần-giữ.
//   3. Cuối cùng mới mượn từ event giữ kề bên (PP→FF liên tiếp — hiếm; timing
//      engine phải chèn nguyên âm/sil giữa các phụ âm giữ).
//   4. Nếu có khoảng trống (gap) kề bên, lấp gap trước khi thu event kề.
//   5. Hàng xóm giữ sàn an toàn (ADR-0100: speech ≥45 ms, pause ≥80 ms;
//      trước đây chỉ giữ 1 ms gây thrashing & nháy [SIL]).
// Input không bị biến đổi — trả về danh sách mới.

import 'viseme_event.dart';

/// Bộ làm mượt coarticulation cho danh sách event.
class Coarticulator {
  Coarticulator._();

  /// Thời lượng giữ tối thiểu cho `PP`/`FF`/`TH` (ms).
  static const int minHoldMs = 60;

  /// Minimum remaining duration of a non-hold speech neighbor when borrowed
  /// from (ADR-0100 D4). Prevents shrinking vowels/consonants down to 1 ms.
  static const int minNeighborSpeechMs = 45;

  /// Minimum remaining duration of an inter-word/clause silence when borrowed
  /// from (ADR-0100 D4). Short silences (< 80 ms) are never cannibalized to 1 ms;
  /// genuine timeline gaps are still filled first per V6 §5.2.
  static const int minNeighborPauseMs = 80;

  /// Enforces minimum hold for every `PP`/`FF`/`TH` in [input] while keeping
  /// monotonicity, total duration, and `phonemeIndex` / `wordIndex` / `stress`.
  static List<VisemeEvent> apply(
    List<VisemeEvent> input, {
    int minHoldMs = Coarticulator.minHoldMs,
    int minNeighborSpeechMs = Coarticulator.minNeighborSpeechMs,
    int minNeighborPauseMs = Coarticulator.minNeighborPauseMs,
  }) {
    if (input.isEmpty) return const [];

    final starts = input.map((e) => e.startMs).toList();
    final ends = input.map((e) => e.endMs).toList();

    int keepFor(int j) {
      final e = input[j];
      if (e.viseme == VisemeId.sil) return minNeighborPauseMs;
      if (e.needsHold) return 1;
      return minNeighborSpeechMs;
    }

    // Borrow from neighbor [j] for hold event [i]: fill the real gap first,
    // then shrink [j] only down to its safe floor.
    int borrowFrom(int i, int j, int deficit) {
      if (deficit <= 0) return 0;
      var borrowed = 0;
      if (j > i) {
        final gap = starts[j] - ends[i];
        if (gap > 0) {
          final take = gap < deficit ? gap : deficit;
          ends[i] += take;
          borrowed += take;
        }
        final rest = deficit - borrowed;
        if (rest > 0) {
          final available = (ends[j] - starts[j]) - keepFor(j);
          if (available > 0) {
            final take = available < rest ? available : rest;
            ends[i] += take;
            starts[j] += take;
            borrowed += take;
          }
        }
      } else {
        final gap = starts[i] - ends[j];
        if (gap > 0) {
          final take = gap < deficit ? gap : deficit;
          starts[i] -= take;
          borrowed += take;
        }
        final rest = deficit - borrowed;
        if (rest > 0) {
          final available = (ends[j] - starts[j]) - keepFor(j);
          if (available > 0) {
            final take = available < rest ? available : rest;
            starts[i] -= take;
            ends[j] -= take;
            borrowed += take;
          }
        }
      }
      return borrowed;
    }

    for (var i = 0; i < input.length; i++) {
      if (!input[i].needsHold) continue;
      var deficit = minHoldMs - (ends[i] - starts[i]);
      if (deficit <= 0) continue;

      // Ưu tiên kề không-cần-giữ (kế trước, trước sau), rồi kề cần-giữ.
      final candidates = <int>[
        if (i + 1 < input.length && !input[i + 1].needsHold) i + 1,
        if (i > 0 && !input[i - 1].needsHold) i - 1,
        if (i + 1 < input.length && input[i + 1].needsHold) i + 1,
        if (i > 0 && input[i - 1].needsHold) i - 1,
      ];
      for (final j in candidates) {
        if (deficit <= 0) break;
        deficit -= borrowFrom(i, j, deficit);
      }
      // Vẫn thiếu (cả hai kề quá ngắn) — giữ nguyên phần đã mượn được.
    }

    return List<VisemeEvent>.generate(
      input.length,
      (i) => input[i].copyWith(startMs: starts[i], endMs: ends[i]),
    );
  }
}
