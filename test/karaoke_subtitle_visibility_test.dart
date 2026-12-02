// Design 3 — Tab Nghe: 2 trục phụ đề Gốc × Dịch (rõ → mờ → ẩn),
// kế thừa TranscriptVisibility của tab Viết (WRITE-TRANSLATE-001).
//
// Khóa: (1) mô hình + migrate khoá cũ `karaoke_show_translation`;
// (2) render nhoè bằng shadow-smear (KHÔNG ImageFilter/MaskFilter);
// (3) ẩn giữ chỗ / affordance trên dòng đang phát; (4) bấm để hiện tạm
// rồi tự mờ lại khi chuyển dòng; (5) không gian sóng ≤112dp khi rèm mở.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/models/subtitle_visibility.dart';
import 'package:in4up/providers/karaoke_settings_provider.dart';
import 'package:in4up/widgets/karaoke_lyrics_line.dart';
import 'package:in4up/widgets/karaoke_transcript_view.dart';
import 'package:in4up_stt/stt_lrc_converter.dart';
import 'package:shared_preferences/shared_preferences.dart';

LrcLine lrc(String text) =>
    LrcLine(timestamp: const Duration(seconds: 2), text: text);

Widget lineHost({
  required KaraokeStyle style,
  LrcLine? lyrics,
  bool active = false,
  String? translation,
  bool sourceRevealed = false,
  bool translationRevealed = false,
  VoidCallback? onTranslationTap,
}) =>
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: KaraokeLyricsLine(
            line: lyrics ?? lrc('Line under test'),
            isActive: active,
            style: style,
            translation: translation,
            sourceRevealed: sourceRevealed,
            translationRevealed: translationRevealed,
            onTranslationTap: onTranslationTap,
          ),
        ),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('KaraokeStyle — 2 trục độc lập, tương thích bool cũ', () {
    test('mặc định: Gốc rõ, Dịch ẩn (đúng nghĩa showTranslation=false)', () {
      const style = KaraokeStyle();
      expect(style.sourceVisibility, SubtitleVisibility.clear);
      expect(style.translationVisibility, SubtitleVisibility.hidden);
      expect(style.showTranslation, isFalse);
    });

    test('showTranslation: true/false dịch sang trục Dịch (rõ/ẩn)', () {
      const legacyOn = KaraokeStyle(showTranslation: true);
      expect(legacyOn.translationVisibility, SubtitleVisibility.clear);
      expect(legacyOn.showTranslation, isTrue);
      const legacyOff = KaraokeStyle(showTranslation: false);
      expect(legacyOff.translationVisibility, SubtitleVisibility.hidden);
    });

    test('copyWith: trục mới thắng bool cũ; bool cũ vẫn đổi được trục', () {
      const base = KaraokeStyle();
      final axisWins = base.copyWith(
        showTranslation: false,
        translationVisibility: SubtitleVisibility.blurred,
      );
      expect(axisWins.translationVisibility, SubtitleVisibility.blurred);
      final legacyOff = base.copyWith(showTranslation: true);
      expect(legacyOff.translationVisibility, SubtitleVisibility.clear);
      final legacyOn =
          const KaraokeStyle(showTranslation: true).copyWith(showTranslation: false);
      expect(legacyOn.translationVisibility, SubtitleVisibility.hidden);
      final sourceAxis = base.copyWith(
        sourceVisibility: SubtitleVisibility.hidden,
      );
      expect(sourceAxis.sourceVisibility, SubtitleVisibility.hidden);
      expect(sourceAxis.translationVisibility, SubtitleVisibility.hidden);
    });

    test('vòng lặp next giống TranscriptVisibility: rõ → mờ → ẩn → rõ', () {
      expect(SubtitleVisibility.clear.next, SubtitleVisibility.blurred);
      expect(SubtitleVisibility.blurred.next, SubtitleVisibility.hidden);
      expect(SubtitleVisibility.hidden.next, SubtitleVisibility.clear);
    });
  });

  group('KaraokeSettingsProvider — lưu 2 trục và migrate khoá cũ', () {
    test('update ghi cả 2 khoá mới + giữ khoá bool tương thích', () async {
      SharedPreferences.setMockInitialValues({});
      final settings = KaraokeSettingsProvider();
      await settings.load();
      await settings.update(settings.style.copyWith(
        sourceVisibility: SubtitleVisibility.hidden,
        translationVisibility: SubtitleVisibility.blurred,
      ));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('karaoke_source_visibility'), 'hidden');
      expect(prefs.getString('karaoke_translation_visibility'), 'blurred');
      expect(prefs.getBool('karaoke_show_translation'), isTrue);

      final restored = KaraokeSettingsProvider();
      await restored.load();
      expect(restored.style.sourceVisibility, SubtitleVisibility.hidden);
      expect(restored.style.translationVisibility, SubtitleVisibility.blurred);
      settings.dispose();
      restored.dispose();
    });

    test('bản cài cũ chỉ có bool → dịch sang trục Dịch; khoá mới thắng bool',
        () async {
      SharedPreferences.setMockInitialValues(
          {'karaoke_show_translation': true});
      final legacy = KaraokeSettingsProvider();
      await legacy.load();
      expect(legacy.style.translationVisibility, SubtitleVisibility.clear);
      expect(legacy.style.sourceVisibility, SubtitleVisibility.clear);
      legacy.dispose();

      SharedPreferences.setMockInitialValues({
        'karaoke_show_translation': false,
        'karaoke_translation_visibility': 'blurred',
        'karaoke_source_visibility': 'hidden',
      });
      final migrated = KaraokeSettingsProvider();
      await migrated.load();
      expect(migrated.style.translationVisibility, SubtitleVisibility.blurred);
      expect(migrated.style.sourceVisibility, SubtitleVisibility.hidden);
      migrated.dispose();
    });
  });

  group('KaraokeLyricsLine — render mờ / ẩn', () {
    testWidgets('gốc mờ: chữ nhoè bằng shadow-smear, giữ nguyên cao dòng',
        (tester) async {
      await tester.pumpWidget(lineHost(
        style: const KaraokeStyle(sourceVisibility: SubtitleVisibility.blurred),
        lyrics: lrc('Line under test'),
      ));
      final text = tester.widget<Text>(find.text('Line under test'));
      // Technique YT-AUDIT-02/IN4-98: glyph gần như trong suốt + shadow kép
      // — KHÔNG ImageFilter (Impeller raster trống), KHÔNG MaskFilter.
      expect(text.style!.shadows, isNotNull);
      expect(text.style!.shadows, hasLength(2));
      expect(text.style!.color, const Color(0x33FFFFFF));
      expect(tester.takeException(), isNull);
    });

    testWidgets('gốc mờ dòng đang phát: bỏ word-highlight (không nền tô)',
        (tester) async {
      final line = LrcLine(
        timestamp: Duration.zero,
        text: 'hello world',
        words: const [
          LrcWord(word: 'hello', start: Duration.zero),
          LrcWord(word: 'world', start: Duration(seconds: 1)),
        ],
      );
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: KaraokeLyricsLine(
            line: line,
            isActive: true,
            words: line.words,
            activeWordIndex: 0,
            style:
                const KaraokeStyle(sourceVisibility: SubtitleVisibility.blurred),
          ),
        ),
      ));
      final text = tester.widget<Text>(find.text('hello world'));
      expect(text.style!.shadows, hasLength(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets('gốc ẩn: dòng đang phát → icon soi; dòng khác → giữ chỗ',
        (tester) async {
      const hidden = KaraokeStyle(sourceVisibility: SubtitleVisibility.hidden);
      await tester.pumpWidget(
          lineHost(style: hidden, lyrics: lrc('Secret line'), active: true));
      expect(find.text('Secret line'), findsNothing);
      expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
          lineHost(style: hidden, lyrics: lrc('Secret line'), active: false));
      expect(find.text('Secret line'), findsOneWidget);
      final opacities = tester.widgetList<Opacity>(find.ancestor(
          of: find.text('Secret line'), matching: find.byType(Opacity)));
      expect(opacities.any((o) => o.opacity == 0), isTrue,
          reason: 'dòng ẩn phải giữ chỗ bằng Opacity 0');
      expect(tester.takeException(), isNull);
    });

    testWidgets('dịch ẩn: không dựng khối (giống cũ showTranslation=false)',
        (tester) async {
      await tester.pumpWidget(lineHost(
        style: const KaraokeStyle(
            translationVisibility: SubtitleVisibility.hidden),
        translation: 'A translation',
      ));
      expect(find.text('A translation'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('dịch mờ: bấm khối để hiện — gọi callback, không đụng seek',
        (tester) async {
      var taps = 0;
      await tester.pumpWidget(lineHost(
        style: const KaraokeStyle(
            translationVisibility: SubtitleVisibility.blurred),
        translation: 'A translation',
        onTranslationTap: () => taps++,
      ));
      final ghost = tester.widget<Text>(find.text('A translation'));
      expect(ghost.style!.shadows, hasLength(2));

      await tester.tap(find.text('A translation'));
      await tester.pump();
      expect(taps, 1);

      // Hiện tạm → chữ rõ trở lại (không còn shadow nhoè).
      await tester.pumpWidget(lineHost(
        style: const KaraokeStyle(
            translationVisibility: SubtitleVisibility.blurred),
        translation: 'A translation',
        translationRevealed: true,
        onTranslationTap: () => taps++,
      ));
      final revealed = tester.widget<Text>(find.text('A translation'));
      expect(revealed.style!.shadows, isNull);
      expect(tester.takeException(), isNull);
    });
  });

  group('KaraokeTranscriptView — bấm để hiện tạm, chuyển dòng là mờ lại', () {
    Widget transcriptHost({
      required int current,
      KaraokeStyle style = const KaraokeStyle(
          sourceVisibility: SubtitleVisibility.hidden),
      List<LrcLine>? lines,
      ValueChanged<LrcLine>? onTap,
    }) {
      final lyrics = lines ?? List.generate(5, (i) => lrc('Line $i'));
      return MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            height: 220,
            child: KaraokeTranscriptView(
              lines: lyrics,
              currentLineIndex: current,
              currentWordIndex: 0,
              wordsForLine: (index) => lyrics[index].words,
              style: style,
              autoFollow: false,
              compact: true,
              translationForLine: (line) => null,
              onLineTap: onTap ?? (_) {},
            ),
          ),
        ),
      );
    }

    testWidgets('bấm dòng đang phát ẩn → hiện chữ; bấm lại → ẩn lại',
        (tester) async {
      final seeks = <LrcLine>[];
      await tester.pumpWidget(transcriptHost(current: 1, onTap: seeks.add));
      expect(find.text('Line 1'), findsNothing);
      expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('karaoke-line-1')));
      await tester.pump();
      expect(find.text('Line 1'), findsOneWidget);
      expect(find.byIcon(Icons.visibility_off_outlined), findsNothing);
      expect(seeks.single.timestamp, const Duration(seconds: 2));

      await tester.tap(find.byKey(const ValueKey('karaoke-line-1')));
      await tester.pump();
      expect(find.text('Line 1'), findsNothing);
      expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
      expect(seeks, hasLength(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets('chuyển dòng: dòng cũ hết hiện tạm, dòng mới vẫn ẩn',
        (tester) async {
      await tester.pumpWidget(transcriptHost(current: 1));
      await tester.tap(find.byKey(const ValueKey('karaoke-line-1')));
      await tester.pump();
      expect(find.text('Line 1'), findsOneWidget);

      await tester.pumpWidget(transcriptHost(current: 2));
      await tester.pump();
      // Dòng 1 quay lại ẩn (giữ chỗ bằng Opacity 0), dòng 2 hiện icon.
      final oldLine = tester.widget<Text>(find.text('Line 1'));
      expect(oldLine.data, 'Line 1');
      final opacities = tester.widgetList<Opacity>(find.ancestor(
          of: find.text('Line 1'), matching: find.byType(Opacity)));
      expect(opacities.any((o) => o.opacity == 0), isTrue);
      expect(find.byKey(const ValueKey('karaoke-line-2')).hitTestable(),
          findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('dòng KHÔNG đang phát vẫn seek khi bấm (không mở peek)',
        (tester) async {
      final seeks = <LrcLine>[];
      await tester.pumpWidget(transcriptHost(current: 1, onTap: seeks.add));
      await tester.tap(find.byKey(const ValueKey('karaoke-line-3')));
      await tester.pump();
      expect(seeks.single.text, 'Line 3');
      // Dòng 3 không phải dòng hiện hành → không mở peek: chữ vẫn bị
      // Opacity 0 (giữ chỗ), không hiện icon soi.
      final opacities = tester.widgetList<Opacity>(find.ancestor(
          of: find.text('Line 3'), matching: find.byType(Opacity)));
      expect(opacities.any((o) => o.opacity == 0), isTrue);
      expect(tester.takeException(), isNull);
    });
  });

  group('Listen — không gian sóng gói gọn khi rèm LRC mở', () {
    test('nguồn khoá sàn 112dp: sóng ≤112, sàn 64 cho kéo trần', () {
      final source = File('lib/screens/listen_mode/listen_mode_screen.dart')
          .readAsStringSync();
      final layout = source.substring(
        source.indexOf('final maxH = (listenViewportH'),
        source.indexOf('final compactCurtain ='),
      );
      // Khoá ngân sách Design 3 — cùng khu với các pin LISTEN-630-01.
      expect(layout, contains('const waveformOpenH = 112.0'));
      expect(layout, contains('final openFloor = (listenViewportH'));
      expect(layout, contains('.clamp(_lrcMinHeight, maxH)'));
      expect(layout, contains('if (displayHeight < openFloor)'));
      // Các pin cũ của audit tuyệt đối không được phá.
      expect(layout, contains('.clamp(_lrcMinHeight, 650.0)'));
      expect(layout, contains('displayHeight > maxH'));
      expect(layout, contains('_lrcHeight = normalized'));
    });
  });
}
