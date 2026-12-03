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
import 'package:in4up/screens/listen_mode/listen_mode_screen.dart';
import 'package:in4up/screens/memory_mode/controllers/memory_controller.dart';
import 'package:in4up/screens/understand_mode/understand_mode_screen.dart';
import 'package:in4up/screens/understand_mode/understand_provider.dart';
import 'package:in4up/screens/understand_mode/widgets/inline_sentence_inspector.dart';
import 'package:in4up_ai/in4up_ai.dart';
import 'package:in4up_stt/stt_lrc_converter.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_queue_player.dart';

class _PlayerWithSimulatedStt extends PlayerProvider {
  _PlayerWithSimulatedStt({required FakeQueueAudio audio, required UnderstandProvider understand})
      : super(
          audioService: audio,
          storage: FakeQueueStorage(),
          understandProvider: understand,
          recordRecentAudio: (_) async {},
          initializeSttService: false,
          loadCachedLrc: false,
        );

  bool _newLrc = false;
  void signalLrcResult() {
    _newLrc = true;
    notifyListeners();
  }

  @override
  bool get lrcJustGenerated => _newLrc;
  @override
  void consumeLrcJustGenerated() => _newLrc = false;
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
  String? lastSpokenText;
  int? lastSpokenLineIndex;

  @override
  bool get hasLyrics => _lines.isNotEmpty;
  @override
  List<TextItem> get lines => _lines;
  @override
  int get currentLineIndex => 0;
  @override
  Future<void> speak(String text, {int? lineIndex, String? language}) async {
    lastSpokenText = text;
    lastSpokenLineIndex = lineIndex;
  }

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
  // Avoid filesystem/plugin work while exercising the real screens.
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
  late FakeQueueAudio audio;
  late _PlayerWithSimulatedStt player;
  late UnderstandProvider understand;
  late KaraokeSettingsProvider karaoke;
  late _NoReadDocument text;
  late _WaveformStub waveform;
  late _SoundlistStub soundlist;
  late _ShadowingStub shadowing;
  late LocaleProvider locale;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    audio = FakeQueueAudio();
    understand = UnderstandProvider();
    karaoke = KaraokeSettingsProvider();
    text = _NoReadDocument();
    waveform = _WaveformStub();
    soundlist = _SoundlistStub();
    shadowing = _ShadowingStub();
    locale = LocaleProvider(await SharedPreferences.getInstance());
    player = _PlayerWithSimulatedStt(audio: audio, understand: understand);
    await player.startQueue([
      const AudioQueueItem(source: 'https://example.test/audio.mp3', title: 'Audio'),
    ], autoPlay: false);
    await Future<void>.delayed(Duration.zero);
    audio.position(const Duration(seconds: 17));
    await Future<void>.delayed(Duration.zero);
    // Simulates the in-memory result of AI while paused: no Read document and
    // no persisted LRC file path is required to display it.
    understand.loadLrcLines(List.generate(30, (index) => LrcLine(
      timestamp: Duration(seconds: index),
      text: 'AI line $index',
    )));
  });

  tearDown(() async {
    player.dispose();
    await Future<void>.delayed(Duration.zero);
    understand.dispose();
    karaoke.dispose();
    text.dispose();
    waveform.dispose();
    soundlist.dispose();
    shadowing.dispose();
    locale.dispose();
  });

  Widget app(Widget screen) => MultiProvider(
    providers: [
      ChangeNotifierProvider<PlayerProvider>.value(value: player),
      ChangeNotifierProvider<UnderstandProvider>.value(value: understand),
      ChangeNotifierProvider<KaraokeSettingsProvider>.value(value: karaoke),
      ChangeNotifierProvider<TextProvider>.value(value: text),
      ChangeNotifierProvider<WaveformProvider>.value(value: waveform),
      ChangeNotifierProvider<SoundlistProvider>.value(value: soundlist),
      ChangeNotifierProvider<ShadowingProvider>.value(value: shadowing),
      ChangeNotifierProvider<LocaleProvider>.value(value: locale),
    ],
    child: MaterialApp(home: Scaffold(body: screen)),
  );

  testWidgets('Understand displays AI lyrics without a Read document', (tester) async {
    await tester.pumpWidget(app(const UnderstandModeScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('understand-karaoke-view')), findsOneWidget);
    expect(find.byKey(const ValueKey('karaoke-line-17')).hitTestable(), findsOneWidget);
    await tester.runAsync(() => karaoke.update(karaoke.style.copyWith(
      displayMode: KaraokeDisplayMode.currentLineOnly,
    )));
    await tester.pump();
    expect(find.byKey(const ValueKey('karaoke-line-17')).hitTestable(), findsOneWidget);
    expect(find.byKey(const ValueKey('karaoke-line-16')), findsNothing);
    expect(find.byKey(const ValueKey('karaoke-line-18')), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('Listen shows paused AI lyrics and respects an explicit hide', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(app(const ListenModeScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('listen-karaoke-view')), findsOneWidget);
    expect(find.byKey(const ValueKey('karaoke-line-17')).hitTestable(), findsOneWidget);
    player.signalLrcResult();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    // A completed generation must not reopen an overlay over the current line.
    expect(find.byKey(const ValueKey('karaoke-line-17')).hitTestable(), findsOneWidget);
    await tester.runAsync(() => karaoke.update(karaoke.style.copyWith(
      displayMode: KaraokeDisplayMode.currentLineOnly,
    )));
    await tester.pump();
    expect(find.byKey(const ValueKey('karaoke-line-17')).hitTestable(), findsOneWidget);
    expect(find.byKey(const ValueKey('karaoke-line-16')), findsNothing);
    expect(find.byKey(const ValueKey('karaoke-line-18')), findsNothing);
    await tester.runAsync(() => karaoke.update(karaoke.style.copyWith(
      displayMode: KaraokeDisplayMode.context,
    )));
    await tester.pump();
    await tester.tap(find.byTooltip('Hide'));
    await tester.pump();
    expect(find.byKey(const ValueKey('listen-karaoke-view')), findsNothing);
    await tester.runAsync(() async {
      audio.position(const Duration(seconds: 18));
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pump();
    expect(find.byKey(const ValueKey('listen-karaoke-view')), findsNothing);

    // The reopen pill and the compact curtain must fit a short, narrow screen.
    await tester.binding.setSurfaceSize(const Size(320, 500));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.keyboard_arrow_up_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('karaoke-line-18')).hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('ADR-0069 D4 (P1.3): Understand opens Text-only studio with TTS and TTS Shadowing without audio', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final noAudioEngine = FakeQueueAudio();
    final emptyUnderstand = UnderstandProvider();
    final noAudioPlayer = _PlayerWithSimulatedStt(
      audio: noAudioEngine,
      understand: emptyUnderstand,
    );
    final plainText = _PlainTextStub([
      TextItem(id: 'l0', content: 'Mindfulness is clear awareness.', translation: 'Chánh niệm là sự tỉnh giác rõ biết.'),
      TextItem(id: 'l1', content: 'Patience calms the mind.'),
    ]);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<PlayerProvider>.value(value: noAudioPlayer),
          ChangeNotifierProvider<UnderstandProvider>.value(value: emptyUnderstand),
          ChangeNotifierProvider<KaraokeSettingsProvider>.value(value: karaoke),
          ChangeNotifierProvider<TextProvider>.value(value: plainText),
          ChangeNotifierProvider<WaveformProvider>.value(value: waveform),
          ChangeNotifierProvider<SoundlistProvider>.value(value: soundlist),
          ChangeNotifierProvider<ShadowingProvider>.value(value: shadowing),
          ChangeNotifierProvider<LocaleProvider>.value(value: locale),
        ],
        child: const MaterialApp(home: Scaffold(body: UnderstandModeScreen())),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byKey(const Key('understand-text-only-view')), findsOneWidget);
    expect(find.byKey(const Key('understand-text-only-banner')), findsOneWidget);
    expect(find.text('Mindfulness is clear awareness.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('understand-text-only-speak-current')));
    await tester.pump();
    expect(plainText.lastSpokenText, 'Mindfulness is clear awareness.');
    expect(plainText.lastSpokenLineIndex, 0);

    await tester.tap(find.byKey(const ValueKey('understand-text-sentence-1')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('understand-text-shadow-1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(shadowing.practiceText, 'Patience calms the mind.');
    expect(find.byKey(const Key('understand-text-only-shadowing-picker')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    noAudioPlayer.dispose();
    emptyUnderstand.dispose();
    plainText.dispose();
  });

  testWidgets('ADR-0069 D4 (P1.3): Understand opens Audio-only studio with 5-slot transport and inline CTA', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 680));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    understand.loadLrcLines(const []);
    await tester.pumpWidget(app(const UnderstandModeScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byKey(const Key('understand-studio-5slot-bar')), findsOneWidget);
    expect(find.byKey(const Key('understand-audio-only-cta')), findsOneWidget);
    expect(find.byKey(const Key('understand-audio-only-add-text')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('ADR-0069 D5 (P2.1): tapping active lyric opens InlineSentenceInspector (Words + Plant clip + Grammar + Sara inline)', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    addTearDown(() {
      InlineSentenceInspector.wordResolverOverride = null;
      InlineSentenceInspector.sentenceAnalyzerOverride = null;
    });

    final memController = MemoryController();
    var waited = Duration.zero;
    while (!memController.isLoaded) {
      const delay = Duration(milliseconds: 5);
      waited += delay;
      if (waited > const Duration(seconds: 5)) {
        fail('MemoryController load timeout');
      }
      await tester.runAsync(() => Future<void>.delayed(delay));
    }

    InlineSentenceInspector.wordResolverOverride = (word) async => WordInsight(
          word: word,
          ipa: '/ˈmaɪnd.fəl.nəs/',
          meaning: 'Chánh niệm tỉnh giác',
          partOfSpeech: 'noun',
        );
    InlineSentenceInspector.sentenceAnalyzerOverride = (sentence) async =>
        AiAnalysis.fromJson({
          'summary': 'Giải thích câu ngay tại chỗ.',
          'grammar': {
            'subject': 'AI',
            'verb': 'line',
            'object': '17',
            'pattern': 'NP',
            'explanation_vi': 'Cấu trúc danh ngữ ngắn gọn.',
          },
          'success': true,
        }, sentence);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<PlayerProvider>.value(value: player),
          ChangeNotifierProvider<UnderstandProvider>.value(value: understand),
          ChangeNotifierProvider<KaraokeSettingsProvider>.value(value: karaoke),
          ChangeNotifierProvider<TextProvider>.value(value: text),
          ChangeNotifierProvider<WaveformProvider>.value(value: waveform),
          ChangeNotifierProvider<SoundlistProvider>.value(value: soundlist),
          ChangeNotifierProvider<ShadowingProvider>.value(value: shadowing),
          ChangeNotifierProvider<LocaleProvider>.value(value: locale),
          ChangeNotifierProvider<MemoryController>.value(value: memController),
        ],
        child: const MaterialApp(home: Scaffold(body: UnderstandModeScreen())),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const ValueKey('karaoke-line-17')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.byKey(const Key('understand-inline-inspector')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('inspector-word-0')));
    await tester.pump();
    expect(find.text('Chánh niệm tỉnh giác'), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const Key('understand-inspector-plant-word')),
    );
    await tester.tap(find.byKey(const Key('understand-inspector-plant-word')));
    await tester.pump();
    expect(memController.allItems.length, 1);
    expect(memController.allItems.first.audioPath, 'https://example.test/audio.mp3');
    expect(memController.allItems.first.audioStart, const Duration(seconds: 17));
    expect(memController.allItems.first.audioEnd, const Duration(seconds: 18));

    await tester.tap(find.byKey(const Key('understand-inspector-mode-grammar')));
    await tester.pump();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('understand-inspector-mode-sara')));
    await tester.pump();
    expect(find.text('Giải thích câu ngay tại chỗ.'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    memController.dispose();
  });

  testWidgets('LISTEN-DESIGN3-01 × Design 2 (Chốt chặn #1 & #2): Dictation/Listen hide presets never blank Tab Hiểu, independent translation pill preserves Tab Nghe provider, and active-line tap does not seek', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 680));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    // Giả lập người dùng bật preset «Chép chính tả» (ẩn gốc + ẩn dịch) ở Tab Nghe.
    await tester.runAsync(
      () => karaoke.update(
        karaoke.style.copyWith(
          sourceVisibility: SubtitleVisibility.hidden,
          translationVisibility: SubtitleVisibility.hidden,
        ),
      ),
    );

    final translatedDoc = _PlainTextStub([
      TextItem(
        id: 't17',
        content: 'AI line 17',
        translation: 'Dòng AI số 17 bản dịch rõ',
      ),
    ]);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<PlayerProvider>.value(value: player),
          ChangeNotifierProvider<UnderstandProvider>.value(value: understand),
          ChangeNotifierProvider<KaraokeSettingsProvider>.value(value: karaoke),
          ChangeNotifierProvider<TextProvider>.value(value: translatedDoc),
          ChangeNotifierProvider<WaveformProvider>.value(value: waveform),
          ChangeNotifierProvider<SoundlistProvider>.value(value: soundlist),
          ChangeNotifierProvider<ShadowingProvider>.value(value: shadowing),
          ChangeNotifierProvider<LocaleProvider>.value(value: locale),
        ],
        child: const MaterialApp(home: Scaffold(body: UnderstandModeScreen())),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Chốt chặn #2: dù Tab Nghe đang «Chép chính tả» (hidden/hidden), Tab Hiểu
    // vẫn hiển thị rõ câu gốc qua karaoke RichText (không trống, không icon ẩn).
    expect(
      find.byKey(const ValueKey('karaoke-line-17')).hitTestable(),
      findsOneWidget,
    );
    expect(find.text('AI line 17', findRichText: true), findsOneWidget);
    expect(find.byIcon(Icons.visibility_off_outlined), findsNothing);
    expect(find.text('Dòng AI số 17 bản dịch rõ'), findsNothing);

    // Bật pill «Bản dịch» riêng của Tab Hiểu → hiện bản dịch rõ ở Tab Hiểu
    // nhưng KHÔNG ghi đè cấu hình «Chép chính tả» của Tab Nghe.
    await tester.tap(find.byKey(const Key('understand-toggle-translation')));
    await tester.pump();
    expect(find.text('Dòng AI số 17 bản dịch rõ'), findsOneWidget);
    expect(karaoke.style.sourceVisibility, SubtitleVisibility.hidden);
    expect(karaoke.style.translationVisibility, SubtitleVisibility.hidden);

    // Chốt chặn #1: chạm dòng ĐANG phát (line 17) mở Inspector tại chỗ, KHÔNG seek;
    // chạm dòng khác (line 18) mới seek.
    final seeksBefore = audio.seeks.length;
    await tester.tap(find.byKey(const ValueKey('karaoke-line-17')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.byKey(const Key('understand-inline-inspector')), findsOneWidget);
    expect(audio.seeks.length, seeksBefore);

    await tester.tap(find.byKey(const ValueKey('karaoke-line-18')));
    await tester.pump();
    expect(audio.seeks.length, greaterThan(seeksBefore));
    expect(audio.seeks.last, const Duration(seconds: 18));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    translatedDoc.dispose();
  });
}
