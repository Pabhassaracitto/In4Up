import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/shadowing/models/shadowing_result.dart';
import 'package:in4up/features/shadowing/providers/shadowing_provider.dart';
import 'package:in4up/features/shadowing/services/lrc_ab_suggestions.dart';
import 'package:in4up/features/word_lookup/services/word_insight_service.dart';
import 'package:in4up/models/audio_queue_item.dart';
import 'package:in4up/models/subtitle_visibility.dart';
import 'package:in4up/models/text_item.dart';
import 'package:in4up/providers/karaoke_settings_provider.dart';
import 'package:in4up/providers/locale_provider.dart';
import 'package:in4up/providers/player_provider.dart';
import 'package:in4up/providers/soundlist_provider.dart';
import 'package:in4up/providers/text_provider.dart';
import 'package:in4up/providers/waveform_provider.dart';
import 'package:in4up/screens/memory_mode/controllers/memory_controller.dart';
import 'package:in4up/screens/understand_mode/models/sentence_inspector_logic.dart';
import 'package:in4up/screens/understand_mode/understand_mode_screen.dart';
import 'package:in4up/screens/understand_mode/understand_provider.dart';
import 'package:in4up/screens/understand_mode/widgets/inline_sentence_inspector.dart';
import 'package:in4up_ai/in4up_ai.dart';
import 'package:in4up_stt/stt_lrc_converter.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_queue_player.dart';

class _TestPlayer extends PlayerProvider {
  _TestPlayer({
    required FakeQueueAudio audio,
    required UnderstandProvider understand,
  }) : super(
          audioService: audio,
          storage: FakeQueueStorage(),
          understandProvider: understand,
          recordRecentAudio: (_) async {},
          initializeSttService: false,
          loadCachedLrc: false,
        );
}

class _NoReadDocument extends ChangeNotifier implements TextProvider {
  @override
  bool get hasLyrics => false;
  @override
  List<TextItem> get lines => const [];
  @override
  int get currentLineIndex => -1;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PlainTextStub extends ChangeNotifier implements TextProvider {
  _PlainTextStub(this._lines);

  final List<TextItem> _lines;

  @override
  bool get hasLyrics => _lines.isNotEmpty;
  @override
  List<TextItem> get lines => _lines;
  @override
  int get currentLineIndex => 0;
  @override
  String? get currentContextSourceRef => '/books/mindfulness.txt';
  @override
  String? get currentContextSourceRefType => 'localText';
  @override
  Future<void> speak(String text, {int? lineIndex, String? language}) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _WaveformStub extends ChangeNotifier implements WaveformProvider {
  @override
  List<double> get waveformData => const [0.2, 0.4, 0.3];
  @override
  List<double> get displayWaveform => waveformData;
  @override
  String? get currentFilePath => 'https://example.test/audio.mp3';
  @override
  Duration get audioDuration => const Duration(minutes: 2);
  @override
  bool get isLoading => true;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SoundlistStub extends ChangeNotifier implements SoundlistProvider {
  @override
  bool get autoTocRunning => false;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ShadowingStub extends ChangeNotifier implements ShadowingProvider {
  String _practiceText = '';

  @override
  ShadowingState get state => ShadowingState.idle;
  @override
  bool get isPlaying => false;
  @override
  bool get isRecording => false;
  @override
  int get completedRepetitions => 0;
  @override
  double get similarityScore => 0.0;
  @override
  String? get analysisError => null;
  @override
  String? get userRecordingPath => null;
  @override
  ShadowingResult? get currentResult => null;
  @override
  String get practiceText => _practiceText;
  @override
  void setPracticeText(String text) {
    _practiceText = text;
    notifyListeners();
  }

  @override
  List<AbSuggestion> get sentenceSuggestions => const [];
  @override
  int get selectedSentenceIndex => -1;
  @override
  AbSuggestion? get selectedSentence => null;
  @override
  void setSentenceSuggestions({
    required String? audioPath,
    required List<AbSuggestion> suggestions,
  }) {}
  @override
  bool selectSentence(int index) => false;
  @override
  void setLoopRegion(Duration start, Duration end) {}
  @override
  int get repeatCount => 1;
  @override
  void setRepeatCount(int count, {bool markCustom = true}) {}
  @override
  double get playbackSpeed => 1.0;
  @override
  void setPlaybackSpeed(double speed, {bool markCustom = true}) {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ADR-0069 D5 · PLAN-063 (P2.1) — Sentence Inspector pure logic', () {
    test('tokenizeInspectableWords preserves exact character offsets across contractions and Unicode', () {
      const sentence = "Don't lose mindfulness, chánh niệm!";
      final spans = tokenizeInspectableWords(sentence);
      expect(
        spans.map((s) => s.surface).toList(),
        ["Don't", 'lose', 'mindfulness', 'chánh', 'niệm'],
      );
      for (final span in spans) {
        expect(
          sentence.substring(span.startOffset, span.endOffset),
          span.surface,
        );
      }
    });

    test('computeSentenceClipRange computes exact LRC bounds and falls back cleanly on final line', () {
      final timestamps = [
        const Duration(seconds: 4),
        const Duration(seconds: 9),
        const Duration(seconds: 15),
      ];

      final first = computeSentenceClipRange(timestamps: timestamps, index: 0);
      expect(first.start, const Duration(seconds: 4));
      expect(first.end, const Duration(seconds: 9));

      final lastWithTrack = computeSentenceClipRange(
        timestamps: timestamps,
        index: 2,
        trackDuration: const Duration(seconds: 21),
      );
      expect(lastWithTrack.start, const Duration(seconds: 15));
      expect(lastWithTrack.end, const Duration(seconds: 21));

      final lastWithoutTrack = computeSentenceClipRange(
        timestamps: timestamps,
        index: 2,
      );
      expect(lastWithoutTrack.start, const Duration(seconds: 15));
      expect(lastWithoutTrack.end, const Duration(seconds: 19));
    });

    test('Chốt chặn #2 & #4 (LISTEN-DESIGN3-01 × Design 2): resolveUnderstandKaraokeStyle keeps Tab Hiểu clear while karaoke_* stays 0% coupled', () {
      const dictationPreset = KaraokeStyle(
        sourceVisibility: SubtitleVisibility.hidden,
        translationVisibility: SubtitleVisibility.hidden,
      );
      final inUnderstand = resolveUnderstandKaraokeStyle(dictationPreset);
      expect(inUnderstand.sourceVisibility, SubtitleVisibility.clear);
      expect(inUnderstand.translationVisibility, SubtitleVisibility.hidden);

      final toggledTrans = resolveUnderstandKaraokeStyle(
        dictationPreset,
        translationOverride: true,
      );
      expect(toggledTrans.sourceVisibility, SubtitleVisibility.clear);
      expect(toggledTrans.translationVisibility, SubtitleVisibility.clear);

      const listenBlurPreset = KaraokeStyle(
        sourceVisibility: SubtitleVisibility.blurred,
        translationVisibility: SubtitleVisibility.blurred,
      );
      final unblurredInUnderstand =
          resolveUnderstandKaraokeStyle(listenBlurPreset);
      expect(unblurredInUnderstand.sourceVisibility, SubtitleVisibility.clear);
      expect(
        unblurredInUnderstand.translationVisibility,
        SubtitleVisibility.clear,
      );

      // Chốt chặn #4: karaoke_transcript_view.dart & karaoke_lyrics_line.dart
      // hoàn toàn không bị nhồi InlineSentenceInspector / StructureSection.
      for (final path in [
        'lib/widgets/karaoke_transcript_view.dart',
        'lib/widgets/karaoke_lyrics_line.dart',
      ]) {
        final src = File(path).readAsStringSync();
        expect(src, isNot(contains('InlineSentenceInspector')));
        expect(src, isNot(contains('StructureSection')));
        expect(src, isNot(contains('understand_mode')));
      }
    });
  });

  group('ADR-0069 D5 · PLAN-063 (P2.1) — UnderstandModeScreen InlineSentenceInspector integration', () {
    late FakeQueueAudio audio;
    late _TestPlayer player;
    late UnderstandProvider understand;
    late KaraokeSettingsProvider karaoke;
    late _NoReadDocument noReadText;
    late _WaveformStub waveform;
    late _SoundlistStub soundlist;
    late _ShadowingStub shadowing;
    late LocaleProvider locale;
    late MemoryController memoryController;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      audio = FakeQueueAudio();
      understand = UnderstandProvider();
      karaoke = KaraokeSettingsProvider();
      noReadText = _NoReadDocument();
      waveform = _WaveformStub();
      soundlist = _SoundlistStub();
      shadowing = _ShadowingStub();
      locale = LocaleProvider(await SharedPreferences.getInstance());
      memoryController = MemoryController();
      while (!memoryController.isLoaded) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }

      player = _TestPlayer(audio: audio, understand: understand);
      await player.startQueue([
        const AudioQueueItem(
          source: 'https://example.test/audio.mp3',
          title: 'Evening Dhamma',
        ),
      ], autoPlay: false);
      await Future<void>.delayed(Duration.zero);
      audio.position(const Duration(seconds: 5));
      await Future<void>.delayed(Duration.zero);

      understand.loadLrcLines([
        LrcLine(
          timestamp: const Duration(seconds: 0),
          text: 'Breathe in gently and relax.',
        ),
        LrcLine(
          timestamp: const Duration(seconds: 5),
          text: 'Mindfulness calms every storm.',
        ),
        LrcLine(
          timestamp: const Duration(seconds: 11),
          text: 'Peace abides within clarity.',
        ),
      ]);

      InlineSentenceInspector.wordResolverOverride = (word) async =>
          WordInsight(
            word: word,
            ipa: '/ˈmaɪnd.fəl.nəs/',
            meaning: 'Chánh niệm tỉnh giác',
            partOfSpeech: 'noun',
          );
      InlineSentenceInspector.sentenceAnalyzerOverride = (sentence) async =>
          AiAnalysis.fromJson({
            'summary': 'Câu khẳng định sức mạnh làm lắng dịu tâm của chánh niệm.',
            'grammar': {
              'subject': 'Mindfulness',
              'verb': 'calms',
              'object': 'every storm',
              'pattern': 'S + V + O',
              'explanation_vi': 'Hiện tại đơn diễn tả chân lý phổ quát.',
            },
            'success': true,
          }, sentence);
    });

    tearDown(() async {
      InlineSentenceInspector.wordResolverOverride = null;
      InlineSentenceInspector.sentenceAnalyzerOverride = null;
      player.dispose();
      await Future<void>.delayed(Duration.zero);
      memoryController.dispose();
      understand.dispose();
      karaoke.dispose();
      noReadText.dispose();
      waveform.dispose();
      soundlist.dispose();
      shadowing.dispose();
      locale.dispose();
    });

    testWidgets('Karaoke Sync: tapping active line opens InlineSentenceInspector (Words + Plant clip + Grammar + Sara inline)', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<PlayerProvider>.value(value: player),
            ChangeNotifierProvider<UnderstandProvider>.value(value: understand),
            ChangeNotifierProvider<KaraokeSettingsProvider>.value(
              value: karaoke,
            ),
            ChangeNotifierProvider<TextProvider>.value(value: noReadText),
            ChangeNotifierProvider<WaveformProvider>.value(value: waveform),
            ChangeNotifierProvider<SoundlistProvider>.value(value: soundlist),
            ChangeNotifierProvider<ShadowingProvider>.value(value: shadowing),
            ChangeNotifierProvider<LocaleProvider>.value(value: locale),
            ChangeNotifierProvider<MemoryController>.value(
              value: memoryController,
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              extendBody: true,
              bottomNavigationBar: SizedBox(
                key: Key('test-understand-bottom-nav'),
                height: 88,
              ),
              body: UnderstandModeScreen(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      final syncNavTop = tester
          .getTopLeft(find.byKey(const Key('test-understand-bottom-nav')))
          .dy;
      final barRect =
          tester.getRect(find.byKey(const Key('understand-studio-5slot-bar')));
      expect(
        barRect.bottom,
        lessThanOrEqualTo(syncNavTop),
        reason: 'Thanh 5 nút đáy Tab Hiểu không được lặn dưới bottom nav',
      );

      // Chạm vào dòng đang phát (line 1 @ 5s) mở ngay ngăn Giải phẫu câu tại chỗ.
      await tester.tap(find.byKey(const ValueKey('karaoke-line-1')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));

      expect(
        find.byKey(const Key('understand-inline-inspector')),
        findsOneWidget,
      );
      final syncInspectorRect =
          tester.getRect(find.byKey(const Key('understand-inline-inspector')));
      expect(
        syncInspectorRect.bottom,
        lessThanOrEqualTo(syncNavTop),
        reason: 'InlineSentenceInspector không được tràn xuống dưới bottom nav',
      );

      // 1. Ngăn «Từ & Cụm»: chạm từ đầu tiên "Mindfulness" → hiện nghĩa + IPA → Gieo vào Vườn Nhớ kèm clip [5s..11s].
      await tester.tap(find.byKey(const ValueKey('inspector-word-0')));
      await tester.pump();

      expect(
        find.byKey(const Key('understand-inspector-word-card')),
        findsOneWidget,
      );
      expect(find.text('Chánh niệm tỉnh giác'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const Key('understand-inspector-plant-word')),
      );
      await tester.tap(find.byKey(const Key('understand-inspector-plant-word')));
      await tester.pump();

      expect(memoryController.allItems.length, 1);
      final planted = memoryController.allItems.first;
      expect(planted.word, 'Mindfulness');
      expect(planted.meaning, 'Chánh niệm tỉnh giác');
      expect(planted.context, 'Mindfulness calms every storm.');
      expect(planted.audioPath, 'https://example.test/audio.mp3');
      expect(planted.audioStart, const Duration(seconds: 5));
      expect(planted.audioEnd, const Duration(seconds: 11));

      // 2. Ngăn «Ngữ pháp»: hiển thị phân tích cấu trúc câu từ features/grammar.
      await tester.tap(
        find.byKey(const Key('understand-inspector-mode-grammar')),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      // 3. Ngăn «Hỏi Sara»: giải thích ngay tại chỗ không rời màn hình bài học.
      await tester.tap(find.byKey(const Key('understand-inspector-mode-sara')));
      await tester.pump();
      expect(
        find.text(
          'Câu khẳng định sức mạnh làm lắng dịu tâm của chánh niệm.',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Hiện tại đơn diễn tả chân lý phổ quát.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    testWidgets('Text-only (320×640 narrow screen): InlineSentenceInspector opens without overflow and plants sentence context', (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final emptyAudio = FakeQueueAudio();
      final emptyUnderstand = UnderstandProvider();
      final noAudioPlayer = _TestPlayer(
        audio: emptyAudio,
        understand: emptyUnderstand,
      );
      final plainText = _PlainTextStub([
        TextItem(
          id: 't0',
          content: 'Patience guards the peaceful heart.',
          translation: 'Kham nhẫn hộ trì tâm an tịnh.',
        ),
        TextItem(
          id: 't1',
          content: 'Kindness illuminates every path.',
        ),
      ]);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<PlayerProvider>.value(value: noAudioPlayer),
            ChangeNotifierProvider<UnderstandProvider>.value(
              value: emptyUnderstand,
            ),
            ChangeNotifierProvider<KaraokeSettingsProvider>.value(
              value: karaoke,
            ),
            ChangeNotifierProvider<TextProvider>.value(value: plainText),
            ChangeNotifierProvider<WaveformProvider>.value(value: waveform),
            ChangeNotifierProvider<SoundlistProvider>.value(value: soundlist),
            ChangeNotifierProvider<ShadowingProvider>.value(value: shadowing),
            ChangeNotifierProvider<LocaleProvider>.value(value: locale),
            ChangeNotifierProvider<MemoryController>.value(
              value: memoryController,
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              extendBody: true,
              bottomNavigationBar: SizedBox(
                key: Key('test-textonly-bottom-nav'),
                height: 88,
              ),
              body: UnderstandModeScreen(),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.byKey(const ValueKey('understand-text-inspect-0')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));

      expect(
        find.byKey(const Key('understand-inline-inspector')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      final textNavTop = tester
          .getTopLeft(find.byKey(const Key('test-textonly-bottom-nav')))
          .dy;
      final textInspectorRect =
          tester.getRect(find.byKey(const Key('understand-inline-inspector')));
      expect(
        textInspectorRect.bottom,
        lessThanOrEqualTo(textNavTop),
        reason: 'Ngăn Giải phẫu câu ở Text-only phải nằm trọn phía trên thanh nav',
      );

      await tester.ensureVisible(
        find.byKey(const Key('understand-inspector-plant-sentence')),
      );
      await tester.tap(
        find.byKey(const Key('understand-inspector-plant-sentence')),
      );
      await tester.pump();

      expect(
        memoryController.hasWord('Patience guards the peaceful heart.'),
        isTrue,
      );
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      noAudioPlayer.dispose();
      emptyUnderstand.dispose();
      plainText.dispose();
    });
  });
}
