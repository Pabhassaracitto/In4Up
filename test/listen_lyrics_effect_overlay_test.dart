// THƯ-53 / LISTEN-LYRICS-EFFECTS-001 — lớp phủ hiệu ứng + cài đặt.
//
// Khoá các hợp đồng mà thư 53 gọi là điều kiện nghiệm thu:
//   * mặc định Thường (plain) ⇒ KHÔNG dựng lớp phủ, không ticker, chữ nguyên;
//   * bật Bụi vàng/Lá bay ⇒ có painter, chữ vẫn tìm thấy (semantics/văn bản
//     không bị thay thế);
//   * lấy mẫu MỘT lần cho mỗi dòng, KHÔNG mỗi khung hình;
//   * giảm chuyển động / thiếu mốc / cửa sổ quá ngắn ⇒ trả về chữ thường;
//   * cài đặt lưu bền: mặc định plain, giá trị lạ không làm vỡ, đọc lại đúng.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/models/lyrics_effect_mode.dart';
import 'package:in4up/providers/karaoke_settings_provider.dart';
import 'package:in4up/services/lyrics_effect_timing.dart';
import 'package:in4up/widgets/karaoke_lyrics_line.dart';
import 'package:in4up/widgets/lyrics_effects/lyrics_effect_overlay.dart';
import 'package:in4up/widgets/lyrics_effects/lyrics_effect_painter.dart';
import 'package:in4up_stt/stt_lrc_converter.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _window = LyricsEffectWindow(
  start: Duration.zero,
  end: Duration(seconds: 4),
);

bool hasEffectPainter(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .any((paint) => paint.painter is LyricsEffectPainter);

Widget host({
  required LyricsEffectMode mode,
  required Duration Function() positionOf,
  LyricsEffectWindow? window = _window,
  bool reduceMotion = false,
  bool enabled = true,
  void Function(int points)? onSampled,
  String text = 'Xin chào các bạn',
}) {
  return MaterialApp(
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: Scaffold(
          body: Center(
            child: SizedBox(
              width: 260,
              child: LyricsEffectOverlay(
                mode: mode,
                window: window,
                positionOf: positionOf,
                enabled: enabled,
                onSampled: onSampled,
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 17, color: Colors.white),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('lớp phủ hiệu ứng', () {
    testWidgets('chế độ Thường ⇒ không dựng lớp phủ, chữ nguyên vẹn', (
      tester,
    ) async {
      var samples = 0;
      await tester.pumpWidget(
        host(
          mode: LyricsEffectMode.plain,
          positionOf: () => const Duration(seconds: 1),
          onSampled: (_) => samples++,
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(hasEffectPainter(tester), isFalse);
      expect(samples, 0);
      expect(find.text('Xin chào các bạn'), findsOneWidget);
    });

    testWidgets('Bụi vàng: có painter, chữ vẫn đọc được, lấy mẫu MỘT lần', (
      tester,
    ) async {
      var position = const Duration(milliseconds: 200);
      var samples = 0;
      await tester.pumpWidget(
        host(
          mode: LyricsEffectMode.goldDust,
          positionOf: () => position,
          onSampled: (_) => samples++,
        ),
      );
      await tester.pump(); // post-frame: lấy mẫu + setState
      await tester.pump(const Duration(milliseconds: 16));

      expect(hasEffectPainter(tester), isTrue);
      expect(samples, 1);
      expect(find.text('Xin chào các bạn'), findsOneWidget);

      // 10 khung hình nguồn phát tiến: KHÔNG được lấy mẫu lại.
      for (var i = 0; i < 10; i++) {
        position += const Duration(milliseconds: 120);
        await tester.pump(const Duration(milliseconds: 120));
      }
      expect(samples, 1);
      expect(hasEffectPainter(tester), isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('Lá bay: painter dùng đúng chế độ lá', (tester) async {
      await tester.pumpWidget(
        host(
          mode: LyricsEffectMode.leafLetters,
          positionOf: () => const Duration(milliseconds: 400),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));

      final painters = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((paint) => paint.painter)
          .whereType<LyricsEffectPainter>()
          .toList();
      expect(painters, isNotEmpty);
      expect(painters.first.mode, LyricsEffectMode.leafLetters);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('giảm chuyển động ⇒ chữ thường, không painter', (tester) async {
      await tester.pumpWidget(
        host(
          mode: LyricsEffectMode.goldDust,
          reduceMotion: true,
          positionOf: () => const Duration(milliseconds: 400),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(hasEffectPainter(tester), isFalse);
      expect(find.text('Xin chào các bạn'), findsOneWidget);
    });

    testWidgets('thiếu mốc thời gian ⇒ chữ thường', (tester) async {
      await tester.pumpWidget(
        host(
          mode: LyricsEffectMode.goldDust,
          window: null,
          positionOf: () => const Duration(milliseconds: 400),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(hasEffectPainter(tester), isFalse);
    });

    testWidgets('cửa sổ quá ngắn ⇒ chữ thường (không chuyển cảnh vụn)', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          mode: LyricsEffectMode.goldDust,
          window: const LyricsEffectWindow(
            start: Duration.zero,
            end: Duration(milliseconds: 200),
          ),
          positionOf: () => const Duration(milliseconds: 100),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(hasEffectPainter(tester), isFalse);
    });

    testWidgets('text scale lớn vẫn lấy được mẫu (không đoán theo fontSize)',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.6)),
              child: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 260,
                    child: LyricsEffectOverlay(
                      mode: LyricsEffectMode.goldDust,
                      window: _window,
                      positionOf: () => const Duration(milliseconds: 300),
                      child: const Text(
                        'Chữ lớn vẫn đọc được',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 17, color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(hasEffectPainter(tester), isTrue);
      expect(find.text('Chữ lớn vẫn đọc được'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('TickerMode tắt (panel ẩn/route khác) ⇒ chữ thường', (
      tester,
    ) async {
      await tester.pumpWidget(
        TickerMode(
          enabled: false,
          child: host(
            mode: LyricsEffectMode.goldDust,
            positionOf: () => const Duration(milliseconds: 400),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(hasEffectPainter(tester), isFalse);
    });

    testWidgets('enabled=false (tắt tạm) ⇒ chữ thường', (tester) async {
      await tester.pumpWidget(
        host(
          mode: LyricsEffectMode.goldDust,
          enabled: false,
          positionOf: () => const Duration(milliseconds: 400),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(hasEffectPainter(tester), isFalse);
    });

    testWidgets('dòng quá dài ⇒ chữ thường (sampler từ chối)', (tester) async {
      // > 320 ký tự (trần lấy mẫu của mức chuẩn) ⇒ sampler từ chối.
      final long = 'một dòng rất dài ' * 25;
      await tester.pumpWidget(
        host(
          mode: LyricsEffectMode.goldDust,
          text: long,
          positionOf: () => const Duration(milliseconds: 400),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(hasEffectPainter(tester), isFalse);
      expect(find.text(long), findsOneWidget);
    });
  });

  group('KaraokeLyricsLine — hiệu ứng không đụng chữ thường', () {
    LrcLine line(String text) => LrcLine(
          timestamp: const Duration(seconds: 2),
          text: text,
        );

    testWidgets('mặc định plain ⇒ không phủ, không đổi văn bản', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: KaraokeLyricsLine(
              line: line('Hơi thở vào, hơi thở ra'),
              isActive: true,
              style: const KaraokeStyle(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 16));
      expect(hasEffectPainter(tester), isFalse);
      expect(find.text('Hơi thở vào, hơi thở ra'), findsOneWidget);
    });

    testWidgets('bật Bụi vàng ở dòng đang phát ⇒ có lớp phủ, chữ vẫn còn', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: KaraokeLyricsLine(
              line: line('Hơi thở vào, hơi thở ra'),
              isActive: true,
              style: const KaraokeStyle(
                lyricsEffect: LyricsEffectMode.goldDust,
              ),
              effectWindow: _window,
              positionOf: () => const Duration(milliseconds: 300),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(hasEffectPainter(tester), isTrue);
      expect(find.text('Hơi thở vào, hơi thở ra'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  group('KaraokeSettingsProvider — lưu bền hiệu ứng lời', () {
    test('chưa có khoá ⇒ Thường (plain)', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final provider = KaraokeSettingsProvider();
      await provider.load();
      expect(provider.style.lyricsEffect, LyricsEffectMode.plain);
    });

    test('đọc lại đúng giá trị đã lưu', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'karaoke_lyrics_effect': 'leaf_letters',
      });
      final provider = KaraokeSettingsProvider();
      await provider.load();
      expect(provider.style.lyricsEffect, LyricsEffectMode.leafLetters);
    });

    test('giá trị lạ ⇒ giữ mặc định, không ném', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'karaoke_lyrics_effect': 'warp_drive',
      });
      final provider = KaraokeSettingsProvider();
      await provider.load();
      expect(provider.style.lyricsEffect, LyricsEffectMode.plain);
    });

    test('update ghi khoá mới và giữ nguyên các trục khác', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final provider = KaraokeSettingsProvider();
      await provider.load();
      await provider.update(
        provider.style.copyWith(lyricsEffect: LyricsEffectMode.goldDust),
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('karaoke_lyrics_effect'), 'gold_dust');

      final reloaded = KaraokeSettingsProvider();
      await reloaded.load();
      expect(reloaded.style.lyricsEffect, LyricsEffectMode.goldDust);
      expect(reloaded.style.displayMode, provider.style.displayMode);
      expect(
        reloaded.style.sourceVisibility,
        provider.style.sourceVisibility,
      );
    });
  });
}
