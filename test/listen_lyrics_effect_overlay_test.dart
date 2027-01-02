// THƯ-53 / LISTEN-LYRICS-EFFECTS-001 — lớp phủ hiệu ứng + cài đặt.
//
// Khoá các hợp đồng mà thư 53 gọi là điều kiện nghiệm thu:
//   * mặc định Thường (plain) ⇒ KHÔNG dựng lớp phủ, không ticker, chữ nguyên;
//   * bật Bụi vàng/Lá bay ⇒ có painter, chữ vẫn tìm thấy (semantics/văn bản
//     không bị thay thế);
//   * lấy mẫu MỘT lần cho mỗi dòng, KHÔNG mỗi khung hình;
//   * giảm chuyển động / thiếu mốc / cửa sổ quá ngắn / dòng quá dài ⇒ chữ thường;
//   * PAUSE là ĐỨNG YÊN (tín hiệu phát thật, không suy từ mẫu vị trí), resume
//     chạy tiếp, seek lùi theo đúng vị trí mới, app xuống nền thì dừng ticker;
//   * cài đặt lưu bền: mặc định plain, giá trị lạ không làm vỡ, đọc lại đúng.
//
// HUB rà 2027-01-02: hai ca từng đỏ trên CI (`dòng quá dài`, `Bụi vàng ở dòng
// đang phát`) có NGUYÊN NHÂN GỐC trong sản phẩm, không phải ở expectation:
//   1. nhánh lấy mẫu thất bại không `setState` ⇒ cây vẫn giữ painter cũ;
//   2. `KaraokeLyricsLine` đọc `effectMode` song song với `style.lyricsEffect`
//      ⇒ đặt chế độ ở style mà không có lớp phủ.
// Cả hai đã sửa ở sản phẩm; các ca dưới đây khoá lại để không tái phát.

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

Iterable<LyricsEffectPainter> effectPainters(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((paint) => paint.painter)
    .whereType<LyricsEffectPainter>();

bool hasEffectPainter(WidgetTester tester) => effectPainters(tester).isNotEmpty;

/// Khung hình hiện tại của painter đầu tiên (`null` = chưa có khung hình nào).
LyricsEffectFrame? currentFrame(WidgetTester tester) {
  final painters = effectPainters(tester);
  return painters.isEmpty ? null : painters.first.frames.frame;
}

Widget host({
  required LyricsEffectMode mode,
  required Duration Function() positionOf,
  LyricsEffectWindow? window = _window,
  bool reduceMotion = false,
  bool enabled = true,
  bool Function()? playingOf,
  Listenable? playbackSignal,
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
                playingOf: playingOf ?? () => true,
                playbackSignal: playbackSignal,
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

      final painters = effectPainters(tester).toList();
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

    testWidgets('text scale lớn vẫn lấy được mẫu (không đoán theo fontSize)', (
      tester,
    ) async {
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
                      playingOf: () => true,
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

    testWidgets('thiếu tín hiệu phát (playingOf null) ⇒ chữ thường, không đoán', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: LyricsEffectOverlay(
                mode: LyricsEffectMode.goldDust,
                window: _window,
                positionOf: () => const Duration(milliseconds: 400),
                child: const Text('Không có tín hiệu phát'),
              ),
            ),
          ),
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

  group('thời gian phát THẬT — pause/resume/seek/ lifecycle', () {
    testWidgets('pause ngay sau khi tiến ⇒ khung hình ĐỨNG YÊN, không cộng dồn', (
      tester,
    ) async {
      var position = const Duration(milliseconds: 200);
      var playing = true;
      final signal = ValueNotifier<bool>(true);

      await tester.pumpWidget(
        host(
          mode: LyricsEffectMode.goldDust,
          positionOf: () => position,
          playingOf: () => playing,
          playbackSignal: signal,
        ),
      );
      await tester.pump();

      // Đang phát: mỗi khung hình nguồn phát tiến ⇒ có khung hình hiệu ứng.
      for (var i = 0; i < 3; i++) {
        position += const Duration(milliseconds: 120);
        await tester.pump(const Duration(milliseconds: 120));
      }
      final whilePlaying = currentFrame(tester);
      expect(whilePlaying, isNotNull);

      // PAUSE: tín hiệu phát THẬT chuyển false, vị trí đứng yên.
      playing = false;
      signal.value = false;
      await tester.pump();
      final atPause = currentFrame(tester);
      expect(atPause, isNotNull);

      // Trôi 8 khung hình khi đang pause: khung hình phải GIỮ NGUYÊN.
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 80));
      }
      final afterPause = currentFrame(tester);
      expect(afterPause, isNotNull);
      expect(
        afterPause!.sameAs(atPause),
        isTrue,
        reason: 'pause phải đứng yên — không được cộng thêm 400 ms trôi',
      );

      // RESUME: phát lại ⇒ khung hình tiến tiếp.
      playing = true;
      signal.value = true;
      position += const Duration(milliseconds: 120);
      await tester.pump(const Duration(milliseconds: 120));
      final resumed = currentFrame(tester);
      expect(resumed, isNotNull);
      expect(
        resumed!.sameAs(atPause),
        isFalse,
        reason: 'resume phải chạy tiếp từ vị trí thật',
      );

      await tester.pumpWidget(const SizedBox.shrink());
      signal.dispose();
    });

    testWidgets('chưa phát ⇒ có lớp phủ nhưng KHÔNG có khung hình nào', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          mode: LyricsEffectMode.goldDust,
          positionOf: () => const Duration(milliseconds: 400),
          playingOf: () => false,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(hasEffectPainter(tester), isTrue);
      expect(currentFrame(tester), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('seek lùi khi đang phát ⇒ khung hình theo vị trí mới', (
      tester,
    ) async {
      var position = const Duration(milliseconds: 1500);
      await tester.pumpWidget(
        host(
          mode: LyricsEffectMode.goldDust,
          positionOf: () => position,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      final atLate = currentFrame(tester);
      expect(atLate, isNotNull);

      position = const Duration(milliseconds: 600);
      await tester.pump(const Duration(milliseconds: 120));
      final atEarly = currentFrame(tester);
      expect(atEarly, isNotNull);
      expect(atEarly!.overall, lessThan(atLate!.overall));
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('app xuống nền ⇒ bỏ lớp phủ, dừng ticker; quay lại ⇒ có ngay', (
      tester,
    ) async {
      var position = const Duration(milliseconds: 200);
      await tester.pumpWidget(
        host(
          mode: LyricsEffectMode.goldDust,
          positionOf: () => position,
        ),
      );
      await tester.pump();
      position += const Duration(milliseconds: 120);
      await tester.pump(const Duration(milliseconds: 120));
      expect(currentFrame(tester), isNotNull);

      // Xuống nền: không vẽ, không ticker (nhường CPU cho app khác).
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(hasEffectPainter(tester), isFalse);
      expect(find.text('Xin chào các bạn'), findsOneWidget);

      // Quay lại: lớp phủ phải có NGAY (không chờ một lần dựng lại ngẫu nhiên).
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(hasEffectPainter(tester), isTrue);
      final atResume = currentFrame(tester);

      position += const Duration(milliseconds: 120);
      await tester.pump(const Duration(milliseconds: 120));
      final after = currentFrame(tester);
      expect(after, isNotNull);
      expect(after!.sameAs(atResume), isFalse);

      await tester.pumpWidget(const SizedBox.shrink());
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
              // Chế độ nằm ở STYLE — một nguồn sự thật (xem doc của widget).
              style: const KaraokeStyle(
                lyricsEffect: LyricsEffectMode.goldDust,
              ),
              effectWindow: _window,
              positionOf: () => const Duration(milliseconds: 300),
              playingOf: () => true,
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

    testWidgets('dòng KHÔNG phát không có lớp phủ dù bật hiệu ứng', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: KaraokeLyricsLine(
              line: line('Dòng khác'),
              isActive: false,
              style: const KaraokeStyle(
                lyricsEffect: LyricsEffectMode.goldDust,
              ),
              effectWindow: _window,
              positionOf: () => const Duration(milliseconds: 300),
              playingOf: () => true,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 16));
      expect(hasEffectPainter(tester), isFalse);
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
