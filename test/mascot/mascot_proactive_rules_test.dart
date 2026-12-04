// test/mascot/mascot_proactive_rules_test.dart
//
// MASCOT-006 — test luật quản gia chủ động với SNAPSHOT GIẢ (PLAN-053 §6.1,
// §9 P3). Thuần Dart — không provider, không Flutter runtime.

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mascot/mascot_proactive_rules.dart';

MascotProactiveSnapshot _snap({
  String? reading,
  String? listening,
  int due = 0,
  int streak = 0,
  bool activeToday = false,
  bool isPlaying = false,
  bool isFocusMode = false,
  bool enabled = true,
}) {
  return MascotProactiveSnapshot(
    readingTitle: reading,
    listeningTitle: listening,
    dueWordCount: due,
    streakDays: streak,
    activeToday: activeToday,
    isPlaying: isPlaying,
    isFocusMode: isFocusMode,
    enabled: enabled,
  );
}

void main() {
  group('MASCOT-006 evaluateMascotProactiveHint', () {
    test('đang phát audio → KHÔNG gợi ý (không làm phiền khi nghe)', () {
      expect(
        evaluateMascotProactiveHint(_snap(
          due: 7,
          reading: 'Bài đọc dở',
          isPlaying: true,
        )),
        isNull,
      );
    });

    test('focus mode → KHÔNG gợi ý', () {
      expect(
        evaluateMascotProactiveHint(_snap(due: 7, isFocusMode: true)),
        isNull,
      );
    });

    test('tắt trong Cài đặt → KHÔNG gợi ý', () {
      expect(evaluateMascotProactiveHint(_snap(due: 7, enabled: false)),
          isNull);
    });

    test('ôn từ ưu tiên cao nhất khi có từ đến hạn', () {
      final hint = evaluateMascotProactiveHint(_snap(
        due: 7,
        reading: 'Truyện cổ tích',
        listening: 'Bài nghe A',
        streak: 5,
      ));
      expect(hint, isNotNull);
      expect(hint!.kind, MascotProactiveKind.reviewDue);
      expect(hint.detail, '7');
    });

    test('không có từ đến hạn → tiếp tục đọc trước nghe', () {
      final hint = evaluateMascotProactiveHint(_snap(
        reading: 'Kinh Medio',
        listening: 'Dhammapada audio',
      ));
      expect(hint!.kind, MascotProactiveKind.resumeReading);
      expect(hint.detail, 'Kinh Medio');
    });

    test('chỉ có bài nghe → tiếp tục nghe', () {
      final hint =
          evaluateMascotProactiveHint(_snap(listening: 'Bài nghe dở'));
      expect(hint!.kind, MascotProactiveKind.resumeListening);
      expect(hint.detail, 'Bài nghe dở');
    });

    test('hôm nay chưa học + streak > 0 → nhắc giữ chuỗi', () {
      final hint = evaluateMascotProactiveHint(_snap(streak: 12));
      expect(hint!.kind, MascotProactiveKind.streakNudge);
      expect(hint.detail, '12');
    });

    test('hôm nay ĐÃ học → không nhắc giữ chuỗi', () {
      expect(
        evaluateMascotProactiveHint(_snap(streak: 12, activeToday: true)),
        isNull,
      );
    });

    test('không có dữ liệu thật nào → null (không bịa gợi ý)', () {
      expect(evaluateMascotProactiveHint(_snap()), isNull);
    });

    test('dữ liệu toàn khoảng trắng → coi như không có', () {
      expect(
        evaluateMascotProactiveHint(_snap(reading: '   ', listening: '  ')),
        isNull,
      );
    });
  });

  group('MASCOT-006 cooldown + tổng kết ngày', () {
    test('chưa từng hiện chip → được hiện', () {
      final now = DateTime(2026, 11, 29, 8);
      expect(canShowMascotProactiveChip(lastShownAt: null, now: now), isTrue);
    });

    test('mới hiện cách đây 10 phút → CHƯA qua cooldown', () {
      final now = DateTime(2026, 11, 29, 8);
      expect(
        canShowMascotProactiveChip(
          lastShownAt: now.subtract(const Duration(minutes: 10)),
          now: now,
        ),
        isFalse,
      );
    });

    test('hiện cách đây 46 phút → qua cooldown (45 phút)', () {
      final now = DateTime(2026, 11, 29, 8);
      expect(
        canShowMascotProactiveChip(
          lastShownAt:
              now.subtract(kMascotProactiveChipCooldown +
                  const Duration(minutes: 1)),
          now: now,
        ),
        isTrue,
      );
    });

    test('tổng kết: đã tổng kết hôm nay → không lặp', () {
      final now = DateTime(2026, 11, 29, 8);
      final s = _snap(due: 3, streak: 2);
      expect(
        shouldShowMascotDailySummary(
          snapshot: s,
          summaryShownForDate: '2026-11-29',
          now: now,
        ),
        isFalse,
      );
    });

    test('tổng kết: lần đầu trong ngày + có dữ liệu → hiện', () {
      final now = DateTime(2026, 11, 29, 8);
      final s = _snap(due: 3, streak: 2);
      expect(
        shouldShowMascotDailySummary(
          snapshot: s,
          summaryShownForDate: '2026-11-28',
          now: now,
        ),
        isTrue,
      );
    });

    test('tổng kết rỗng → không hiện (không bịa nội dung)', () {
      final now = DateTime(2026, 11, 29, 8);
      expect(
        shouldShowMascotDailySummary(
          snapshot: _snap(),
          summaryShownForDate: null,
          now: now,
        ),
        isFalse,
      );
    });

    test('dayKey chuẩn yyyy-MM-dd có đệm không', () {
      expect(mascotDayKey(DateTime(2026, 3, 5)), '2026-03-05');
      expect(mascotDayKey(DateTime(2026, 12, 29)), '2026-12-29');
    });

    test('buildMascotDailySummary giữ nguyên dữ liệu thật', () {
      final summary = buildMascotDailySummary(_snap(
        due: 4,
        streak: 9,
        reading: '  Tài liệu X  ',
        listening: 'Bài Y',
      ));
      expect(summary.dueWordCount, 4);
      expect(summary.streakDays, 9);
      expect(summary.readingTitle, 'Tài liệu X');
      expect(summary.listeningTitle, 'Bài Y');
      expect(summary.isEmpty, isFalse);
    });
  });
}
