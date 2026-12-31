// THƯ-53 / LISTEN-LYRICS-EFFECTS-001 — đồng hồ hiệu ứng lời (THUẦN Dart,
// không dựng cây widget).
//
// Khoá những gì thư 53 yêu cầu bằng máy kiểm:
//   * cửa sổ dòng = [mốc dòng, mốc dòng kế); mốc trùng/lùi ⇒ null (KHÔNG bịa
//     timestamp), dòng cuối dùng độ dài dự phòng, kẹp trần;
//   * ngoài cửa sổ ⇒ null (seek lùi/tiến, bài khác, callback đến trễ);
//   * ba pha hội tụ → giữ → phân tán tính từ VỊ TRÍ PHÁT, đơn điệu theo thời
//     gian, chữ không bao giờ mờ dưới sàn đọc;
//   * cùng vị trí ⇒ cùng khung hình (pause giữ trạng thái);
//   * khoá lưu bền ổn định + giá trị lạ không làm vỡ cài đặt.

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/models/lyrics_effect_mode.dart';
import 'package:in4up/providers/karaoke_settings_provider.dart';
import 'package:in4up/services/lyrics_effect_timing.dart';

void main() {
  group('LyricsEffectWindow.fromLine', () {
    test('dòng giữa: cửa sổ = mốc dòng → mốc dòng kế', () {
      final window = LyricsEffectWindow.fromLine(
        start: const Duration(seconds: 2),
        nextStart: const Duration(seconds: 6),
      );
      expect(window, isNotNull);
      expect(window!.start, const Duration(seconds: 2));
      expect(window.end, const Duration(seconds: 6));
      expect(window.duration, const Duration(seconds: 4));
      expect(window.isValid, isTrue);
    });

    test('mốc trùng ⇒ null (không tạo timestamp giả)', () {
      expect(
        LyricsEffectWindow.fromLine(
          start: const Duration(seconds: 3),
          nextStart: const Duration(seconds: 3),
        ),
        isNull,
      );
    });

    test('mốc dòng kế lùi ⇒ null', () {
      expect(
        LyricsEffectWindow.fromLine(
          start: const Duration(seconds: 9),
          nextStart: const Duration(seconds: 4),
        ),
        isNull,
      );
    });

    test('dòng cuối: độ dài dự phòng, không thêm mốc vào dữ liệu', () {
      final window = LyricsEffectWindow.fromLine(
        start: const Duration(seconds: 10),
      );
      expect(window, isNotNull);
      expect(window!.end, const Duration(seconds: 14));
    });

    test('kẹp trần: dòng quá dài không giữ hiệu ứng quá lâu', () {
      final window = LyricsEffectWindow.fromLine(
        start: Duration.zero,
        nextStart: const Duration(seconds: 45),
      );
      expect(window, isNotNull);
      expect(window!.end, const Duration(seconds: 10));
    });
  });

  group('LyricsEffectFrame.at', () {
    final window = LyricsEffectWindow(
      start: Duration.zero,
      end: const Duration(seconds: 4),
    );

    test('ngoài cửa sổ ⇒ null', () {
      expect(
        LyricsEffectFrame.at(
          position: const Duration(milliseconds: -1),
          window: window,
        ),
        isNull,
      );
      expect(
        LyricsEffectFrame.at(
          position: const Duration(seconds: 5),
          window: window,
        ),
        isNull,
      );
      expect(
        LyricsEffectFrame.at(
          position: const Duration(seconds: 1),
          window: null,
        ),
        isNull,
      );
    });

    test('cửa sổ ngắn hơn ngân sách ⇒ null (chữ thường)', () {
      const short = LyricsEffectWindow(
        start: Duration.zero,
        end: Duration(milliseconds: 300),
      );
      expect(
        LyricsEffectFrame.at(
          position: const Duration(milliseconds: 100),
          window: short,
        ),
        isNull,
      );
    });

    test('ba pha theo vị trí phát, đơn điệu, chữ không mờ dưới sàn', () {
      final first = LyricsEffectFrame.at(
        position: Duration.zero,
        window: window,
      );
      expect(first, isNotNull);
      expect(first!.phase, LyricsEffectPhase.converge);
      expect(first.progress, 0);
      expect(
        first.textOpacity,
        closeTo(LyricsEffectFrame.minTextOpacity, 1e-9),
      );

      final middle = LyricsEffectFrame.at(
        position: const Duration(seconds: 2),
        window: window,
      );
      expect(middle, isNotNull);
      expect(middle!.phase, LyricsEffectPhase.hold);
      expect(middle.textOpacity, 1);

      final last = LyricsEffectFrame.at(
        position: const Duration(seconds: 4),
        window: window,
      );
      expect(last, isNotNull);
      expect(last!.phase, LyricsEffectPhase.disperse);
      expect(last.progress, closeTo(1, 1e-9));

      var previousOverall = -1.0;
      for (var ms = 0; ms <= 4000; ms += 40) {
        final frame = LyricsEffectFrame.at(
          position: Duration(milliseconds: ms),
          window: window,
        );
        expect(frame, isNotNull, reason: '$ms nằm trong cửa sổ');
        expect(frame!.overall, greaterThanOrEqualTo(previousOverall));
        expect(
          frame.textOpacity,
          greaterThanOrEqualTo(LyricsEffectFrame.minTextOpacity - 1e-9),
        );
        previousOverall = frame.overall;
      }
    });

    test('pause: cùng vị trí ⇒ cùng khung hình; seek ⇒ khác', () {
      final a = LyricsEffectFrame.at(
        position: const Duration(milliseconds: 1500),
        window: window,
      );
      final b = LyricsEffectFrame.at(
        position: const Duration(milliseconds: 1500),
        window: window,
      );
      expect(a, isNotNull);
      expect(a!.sameAs(b), isTrue);

      final seeked = LyricsEffectFrame.at(
        position: const Duration(milliseconds: 1200),
        window: window,
      );
      expect(a.sameAs(seeked), isFalse);
      expect(a.sameAs(null), isFalse);
    });
  });

  group('chế độ hiệu ứng + ngân sách hạt', () {
    test('mặc định là Thường (plain) và chỉ plain mới không chạy ticker', () {
      expect(const KaraokeStyle().lyricsEffect, LyricsEffectMode.plain);
      expect(
        const KaraokeStyle().copyWith(lyricsEffect: LyricsEffectMode.goldDust)
            .lyricsEffect,
        LyricsEffectMode.goldDust,
      );
      expect(LyricsEffectMode.plain.isAnimated, isFalse);
      expect(LyricsEffectMode.goldDust.isAnimated, isTrue);
      expect(LyricsEffectMode.leafLetters.isAnimated, isTrue);
    });

    test('khoá lưu bền ổn định và giá trị lạ ⇒ null (giữ mặc định)', () {
      expect(lyricsEffectModeToId(LyricsEffectMode.plain), 'plain');
      expect(lyricsEffectModeToId(LyricsEffectMode.goldDust), 'gold_dust');
      expect(lyricsEffectModeToId(LyricsEffectMode.leafLetters), 'leaf_letters');
      expect(lyricsEffectModeFromId('gold_dust'), LyricsEffectMode.goldDust);
      expect(lyricsEffectModeFromId('leaf_letters'),
          LyricsEffectMode.leafLetters);
      expect(lyricsEffectModeFromId('warp_drive'), isNull);
      expect(lyricsEffectModeFromId(null), isNull);
    });

    test('mức nhẹ rẻ hơn mức chuẩn; panel compact dùng mức nhẹ', () {
      const standard = LyricsEffectBudget.standard;
      const light = LyricsEffectBudget.light;
      expect(light.maxParticles, lessThan(standard.maxParticles));
      expect(light.sampleStep, greaterThan(standard.sampleStep));
      expect(
        light.maxSampledCharacters,
        lessThan(standard.maxSampledCharacters),
      );
      expect(standard.maxParticles,
          inInclusiveRange(800, 1200)); // trần khởi đầu của thư 53
      expect(LyricsEffectBudget.forCompact(true).maxParticles,
          light.maxParticles);
      expect(LyricsEffectBudget.forCompact(false).maxParticles,
          standard.maxParticles);
    });
  });
}
