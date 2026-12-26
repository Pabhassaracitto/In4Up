import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:in4up/core/theme/app_theme.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/features/translation/mixed_language_8020.dart';
import 'package:in4up/features/translation/translation_display_mode.dart';
import 'package:in4up/features/translation/translation_service.dart';
import 'package:in4up/features/tts/tts_service.dart';
import 'package:in4up/features/tts/tts_settings.dart';
import 'package:in4up/models/ipa_display_mode.dart';
import 'package:in4up/models/playback_state.dart';
import 'package:in4up/models/read_background.dart';
import 'package:in4up/models/word_analysis.dart';
import 'package:in4up/providers/player_provider.dart';
import 'package:in4up/providers/text_provider.dart';
import 'package:in4up/screens/read_mode/controllers/read_mode_controller.dart';
import 'package:in4up/screens/read_mode/models/playback_recipe.dart';
import 'package:in4up/screens/read_mode/services/playback_controller.dart';
import 'package:in4up/screens/read_mode/widgets/read_focus_view.dart';
import 'package:in4up/screens/read_mode/widgets/read_word_ipa.dart';
import 'package:in4up/screens/read_mode/widgets/text_line_widget.dart';
import 'package:in4up/services/line_ipa_service.dart';
import 'package:in4up/services/syntax_highlighter_service.dart';

import '../translation/support/translation_fakes.dart';
import 'read_edge_audit_001_test.dart' as read_edge_audit;

const _lines = <String>[
  'First sentence gives the reader a little context.',
  'The selected line stays readable while playback changes state.',
  'A final sentence remains available after speech completes.',
];

class _ControlledTts implements TtsService {
  final List<String> spoken = [];
  final List<Completer<void>> _speechGates = [];
  bool isPaused = false;

  @override
  String? get error => null;

  @override
  Future<void> stop() async {
    for (final gate in _speechGates) {
      if (!gate.isCompleted) gate.complete();
    }
  }

  @override
  Future<void> speak(
    String text, {
    String? language,
    TtsReader? reader,
    bool matchVoiceLanguage = false,
  }) {
    spoken.add(text);
    final gate = Completer<void>();
    _speechGates.add(gate);
    return gate.future;
  }

  @override
  Future<void> pause() async {
    isPaused = true;
  }

  @override
  Future<void> resume() async {
    isPaused = false;
  }

  @override
  void configure({
    String? language,
    double? speed,
    double? pitch,
    String? voiceId,
    String? fptApiKey,
    String? zaloApiKey,
    bool? autoDetect,
    TtsPriority? priority,
  }) {}

  void completeSpeech(int index) {
    final gate = _speechGates[index];
    if (!gate.isCompleted) gate.complete();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _IpaOverlayTextProvider extends TextProvider {
  _IpaOverlayTextProvider(_ControlledTts tts) : super(ttsService: tts);

  ReadBackground? testBackground;
  @override
  ReadBackground? get readBackground => testBackground;

  void changeTestBackground(ReadBackground background) {
    testBackground = background;
    notifyListeners();
  }

  @override
  IpaDisplayMode get ipaDisplayMode => IpaDisplayMode.all;

  @override
  List<IpaSegment>? lineIpaSegmentsFor(int index) {
    if (index != 1) return null;
    return const [
      IpaSegment(
        surface: 'The',
        wordCore: 'The',
        ipa: 'ðə',
        phonemes: ['ð', 'ə'],
      ),
    ];
  }
}

class _Player extends ChangeNotifier implements PlayerProvider {
  PlaybackState _state = const PlaybackState();

  @override
  PlaybackState get state => _state;

  @override
  bool get isPlaying => _state.isPlaying;

  void setState(PlaybackStatus status, {required Duration position}) {
    _state = PlaybackState(
      status: status,
      position: position,
      duration: const Duration(minutes: 1),
    );
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Playback extends ChangeNotifier implements PlaybackController {
  @override
  final ValueNotifier<int> activeLineNotifier = ValueNotifier<int>(-1);
  @override
  final ValueNotifier<bool> isSourceNotifier = ValueNotifier<bool>(true);

  bool _running = false;

  @override
  bool get isRunning => _running;

  @override
  PlaybackRecipe get recipe => PlaybackRecipe.enOnly;

  void startAt(int line) {
    _running = true;
    activeLineNotifier.value = line;
    notifyListeners();
  }

  void complete() {
    _running = false;
    activeLineNotifier.value = -1;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  void dispose() {
    activeLineNotifier.dispose();
    isSourceNotifier.dispose();
    super.dispose();
  }
}

class _ReadController extends ChangeNotifier implements ReadModeController {
  final Map<int, GlobalKey> _keys = {};

  @override
  bool get autoSyncEnabled => true;

  @override
  GlobalKey lineKey(int index) => _keys.putIfAbsent(
        index,
        () => GlobalKey(debugLabel: 'test_read_line_$index'),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RegularReadList extends StatelessWidget {
  const _RegularReadList({required this.scrollController});

  final ScrollController scrollController;

  @override
  Widget build(BuildContext context) {
    final lineCount = context.watch<TextProvider>().lines.length;
    return ListView.builder(
      controller: scrollController,
      itemCount: lineCount,
      itemBuilder: (context, index) => TextLineWidget(
        index: index,
        scrollController: scrollController,
      ),
    );
  }
}

void registerReadFocusPlaybackRegressionTests() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late TranslationService translationService;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AppSurfaceTone.reset();
    translationService = translationTestService(
      google: RecordingTranslationEngine('google_free'),
    );
    TranslationService.debugSetInstance(translationService);
  });

  tearDown(() {
    TranslationService.debugSetInstance(null);
    translationService.dispose();
    AppSurfaceTone.reset();
  });

  TextProvider makeDocument(_ControlledTts tts, {bool withIpa = false}) {
    final provider = (withIpa
        ? _IpaOverlayTextProvider(tts)
        : TextProvider(ttsService: tts))..toggleAutoSplit(false);
    provider.loadText(_lines.join('\n'), title: 'Playback regression');
    for (var index = 0; index < provider.lines.length; index++) {
      provider.lines[index] = provider.lines[index].copyWith(
        startTime: Duration(seconds: index * 10),
        endTime: Duration(seconds: (index + 1) * 10),
      );
    }
    provider.setAnalyzedLines([
      for (final line in provider.lines)
        [
          for (final word in SyntaxHighlighterService.tokenizeText(line.content))
            AnalyzedWord(word: word),
        ],
    ]);
    return provider;
  }

  Future<void> waitForSpeechCount(
    WidgetTester tester,
    _ControlledTts tts,
    int count,
  ) async {
    // `pump` flushes async continuations in the widget-test fake clock. A
    // zero-delay Future.delayed here would wait for a timer that no pump can
    // advance while this helper is awaiting it, deadlocking every playback case.
    for (var frame = 0; frame < 10 && tts.spoken.length < count; frame++) {
      await tester.pump();
    }
    expect(tts.spoken.length, greaterThanOrEqualTo(count));
  }

  Future<void> pumpFocusAnimations(WidgetTester tester) async {
    // Focus centering is a 220 ms Scrollable.ensureVisible animation and the
    // selected-row transition is 200 ms. Advance those finite animations
    // directly instead of pumpAndSettle, which can wait on a repeating ticker
    // in nested IPA/translation widgets until the outer CI job times out.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump(const Duration(milliseconds: 250));
  }

  Finder _lineContent(String content) =>
      find.text(content, findRichText: true);

  BoxDecoration lineDecoration(WidgetTester tester, int index) {
    final row = find.byKey(ValueKey('line_swipe_$index'));
    final animated = find.descendant(
      of: row,
      matching: find.byType(AnimatedContainer),
    );
    return tester.widget<AnimatedContainer>(animated.first).decoration!
        as BoxDecoration;
  }

  void expectReadableLine(WidgetTester tester, int index, String content) {
    final richText = tester.widget<RichText>(_lineContent(content));
    final foreground = richText.text.style?.color ?? Colors.white;
    final rowColor = lineDecoration(tester, index).color ?? Colors.transparent;
    final effectiveSurface = Color.alphaBlend(rowColor, AppSurfaceTone.base);
    expect(
      ReadBackgroundPalette.contrast(foreground, effectiveSurface),
      greaterThanOrEqualTo(4.5),
      reason: 'selected line text must stay readable on the active row surface',
    );
  }

  double focusOpacity(WidgetTester tester, String content) {
    final opacity = find.ancestor(
      of: _lineContent(content),
      matching: find.byType(Opacity),
    );
    if (opacity.evaluate().isEmpty) return 1;
    return tester.widget<Opacity>(opacity.first).opacity;
  }

  void expectNoDimOpacity(WidgetTester tester, Finder content) {
    final opacityAncestors = find.ancestor(
      of: content,
      matching: find.byType(Opacity),
    );
    for (final element in opacityAncestors.evaluate()) {
      expect(
        (element.widget as Opacity).opacity,
        1,
        reason: 'Focus must not alpha-wash a nested translation/IPA overlay',
      );
    }
  }

  List<Color> textRunColors(InlineSpan span, [Color? inherited]) {
    final color = span.style?.color ?? inherited;
    if (span is! TextSpan) return const [];
    final colors = <Color>[];
    if ((span.text?.isNotEmpty ?? false) && color != null) colors.add(color);
    for (final child in span.children ?? const <InlineSpan>[]) {
      colors.addAll(textRunColors(child, color));
    }
    return colors;
  }

  final scenarios = [
    for (final background in BackgroundDarkness.values)
      for (final focusMode in <bool>[false, true])
        (background: background, focusMode: focusMode),
  ];
  for (final scenario in scenarios) {
    final background = scenario.background;
    final focusMode = scenario.focusMode;
    final layoutName = focusMode ? 'focus' : 'list';
    testWidgets(
      'keeps real line content and emphasis through playback states '
      '(${background.name}, $layoutName)',
      (tester) async {
        AppSurfaceTone.set(background);
        await tester.binding.setSurfaceSize(const Size(320, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final tts = _ControlledTts();
        final text = makeDocument(tts);
        final player = _Player();
        final playback = _Playback();
        final readController = _ReadController();
        final listScroll = ScrollController();
        addTearDown(() {
          listScroll.dispose();
          readController.dispose();
          playback.dispose();
          player.dispose();
          text.dispose();
        });

        text.setCurrentLine(1);
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<TextProvider>.value(value: text),
              ChangeNotifierProvider<PlayerProvider>.value(value: player),
              ChangeNotifierProvider<PlaybackController>.value(
                value: playback,
              ),
              ChangeNotifierProvider<ReadModeController>.value(
                value: readController,
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.dark(),
              home: Scaffold(
                body: focusMode
                    ? const ReadFocusView()
                    : _RegularReadList(scrollController: listScroll),
              ),
            ),
          ),
        );
        await pumpFocusAnimations(tester);
        final semantics = tester.ensureSemantics();
        try {
          expect(text.lines[1].content, _lines[1]);
          expect(_lineContent(_lines[1]), findsOneWidget);
          expect(find.bySemanticsLabel(_lines[1]), findsWidgets,
              reason: 'the sentence must remain exposed to assistive technology');
          final selectedDecoration = lineDecoration(tester, 1);
          expect(selectedDecoration.color, isNot(Colors.transparent));
          expectReadableLine(tester, 1, _lines[1]);
          if (focusMode) {
            expect(focusOpacity(tester, _lines[1]), 1);
            expect(_lineContent(_lines[0]), findsOneWidget);
            expect(focusOpacity(tester, _lines[0]), 1);
            expectReadableLine(tester, 0, _lines[0]);
          }

          final firstSpeech = text.speakCurrentLine();
          await waitForSpeechCount(tester, tts, 1);
          await pumpFocusAnimations(tester);
          expect(text.isLineBeingSpoken(1), isTrue);
          expect(_lineContent(_lines[1]), findsOneWidget);
          final speakingDecoration = lineDecoration(tester, 1);
          expect(speakingDecoration.color, isNot(Colors.transparent));
          if (!focusMode) {
            expect(speakingDecoration.color, isNot(selectedDecoration.color));
          }
          expectReadableLine(tester, 1, _lines[1]);
          if (focusMode) expect(focusOpacity(tester, _lines[1]), 1);

          // Stop active speech without discarding the reader's current line.
          // Before the fix this set the cursor to -1; focus mode then clamped to
          // line zero and dimmed the line the user had selected.
          await text.stopSpeaking();
          await firstSpeech;
          await pumpFocusAnimations(tester);
          expect(text.currentLineIndex, 1);
          expect(text.isLineBeingSpoken(1), isFalse);
          expect(_lineContent(_lines[1]), findsOneWidget);
          expect(find.bySemanticsLabel(_lines[1]), findsWidgets);
          expect(lineDecoration(tester, 1).color, selectedDecoration.color);
          expectReadableLine(tester, 1, _lines[1]);
          if (focusMode) expect(focusOpacity(tester, _lines[1]), 1);

          final secondSpeech = text.speakCurrentLine();
          await waitForSpeechCount(tester, tts, 2);
          await pumpFocusAnimations(tester);
          expect(text.isLineBeingSpoken(1), isTrue);
          expect(_lineContent(_lines[1]), findsOneWidget);
          expectReadableLine(tester, 1, _lines[1]);
          if (focusMode) expect(focusOpacity(tester, _lines[1]), 1);

          await tts.pause();
          await tester.pump();
          expect(tts.isPaused, isTrue);
          expect(text.currentLineIndex, 1);
          expect(_lineContent(_lines[1]), findsOneWidget);
          expect(lineDecoration(tester, 1).color, speakingDecoration.color);
          expectReadableLine(tester, 1, _lines[1]);
          if (focusMode) expect(focusOpacity(tester, _lines[1]), 1);

          await tts.resume();
          await tester.pump();
          expect(tts.isPaused, isFalse);
          expect(text.isLineBeingSpoken(1), isTrue);
          expect(lineDecoration(tester, 1).color, speakingDecoration.color);
          expectReadableLine(tester, 1, _lines[1]);
          if (focusMode) expect(focusOpacity(tester, _lines[1]), 1);

          // Switch line during speech. Starting the next preview stops the prior
          // TTS request; its stale completion must not clear the new cursor.
          text.setCurrentLine(2);
          playback.startAt(2);
          final thirdSpeech = text.speakCurrentLine();
          await waitForSpeechCount(tester, tts, 3);
          await pumpFocusAnimations(tester);
          await secondSpeech;
          expect(text.currentLineIndex, 2);
          expect(text.isLineBeingSpoken(2), isTrue);
          expect(_lineContent(_lines[2]), findsOneWidget);
          expectReadableLine(tester, 2, _lines[2]);
          if (focusMode) expect(focusOpacity(tester, _lines[2]), 1);

          tts.completeSpeech(2);
          await thirdSpeech;
          await pumpFocusAnimations(tester);
          expect(text.currentLineIndex, 2);
          expect(text.isLineBeingSpoken(2), isFalse);
          expect(_lineContent(_lines[2]), findsOneWidget);
          expect(find.bySemanticsLabel(_lines[2]), findsWidgets);
          expect(lineDecoration(tester, 2).color, isNot(Colors.transparent));
          expectReadableLine(tester, 2, _lines[2]);
          if (focusMode) expect(focusOpacity(tester, _lines[2]), 1);

          // Exercise the separate audio-player path: the run and active line stay
          // live through pause/resume, then the last selected line remains the
          // fallback after the playback notifier clears on completion.
          text.setCurrentLine(2);
          playback.startAt(2);
          player.setState(
            PlaybackStatus.playing,
            position: const Duration(seconds: 25),
          );
          await pumpFocusAnimations(tester);
          expect(playback.isRunning, isTrue);
          expect(player.isPlaying, isTrue);
          expect(_lineContent(_lines[2]), findsOneWidget);
          if (focusMode) expect(focusOpacity(tester, _lines[2]), 1);

          player.setState(
            PlaybackStatus.paused,
            position: const Duration(seconds: 25),
          );
          await pumpFocusAnimations(tester);
          expect(playback.isRunning, isTrue);
          expect(player.isPlaying, isFalse);
          expect(_lineContent(_lines[2]), findsOneWidget);
          expectReadableLine(tester, 2, _lines[2]);
          if (focusMode) expect(focusOpacity(tester, _lines[2]), 1);

          player.setState(
            PlaybackStatus.playing,
            position: const Duration(seconds: 25),
          );
          await pumpFocusAnimations(tester);
          expect(player.isPlaying, isTrue);
          expectReadableLine(tester, 2, _lines[2]);
          if (focusMode) expect(focusOpacity(tester, _lines[2]), 1);

          text.setCurrentLine(1);
          playback.startAt(1);
          player.setState(
            PlaybackStatus.playing,
            position: const Duration(seconds: 15),
          );
          await pumpFocusAnimations(tester);
          expect(text.currentLineIndex, 1);
          expect(_lineContent(_lines[1]), findsOneWidget);
          expectReadableLine(tester, 1, _lines[1]);
          if (focusMode) expect(focusOpacity(tester, _lines[1]), 1);

          playback.complete();
          player.setState(
            PlaybackStatus.completed,
            position: const Duration(seconds: 20),
          );
          await pumpFocusAnimations(tester);
          expect(playback.isRunning, isFalse);
          expect(text.currentLineIndex, 1);
          expect(_lineContent(_lines[1]), findsOneWidget);
          expect(find.bySemanticsLabel(_lines[1]), findsWidgets);
          expect(lineDecoration(tester, 1).color, isNot(Colors.transparent));
          expectReadableLine(tester, 1, _lines[1]);
          if (focusMode) expect(focusOpacity(tester, _lines[1]), 1);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        } finally {
          semantics.dispose();
        }
      },
      timeout: const Timeout(Duration(seconds: 20)),
    );
  }

  testWidgets(
    'Focus leaves actual mixed-language and IPA overlays visible',
    (tester) async {
      AppSurfaceTone.set(BackgroundDarkness.standard);
      await tester.binding.setSurfaceSize(const Size(320, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final tts = _ControlledTts();
      final text = makeDocument(tts, withIpa: true);
      const translation =
          'El lector conserva la línea seleccionada durante la reproducción.';
      text.lines[1] = text.lines[1].copyWith(translation: translation);
      text.setCurrentLine(1);
      text.setTranslationDisplayMode(TranslationDisplayMode.mixed8020);
      expect(text.translationDisplayMode, TranslationDisplayMode.mixed8020);
      expect(text.lines[1].translation, translation);
      final mixedResult = buildMixed8020(_lines[1], translation);
      expect(mixedResult.hasKeywords, isTrue);
      expect(mixedResult.text, contains('lector'));
      final player = _Player();
      final playback = _Playback();
      final readController = _ReadController();
      addTearDown(() {
        readController.dispose();
        playback.dispose();
        player.dispose();
        text.dispose();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<TextProvider>.value(value: text),
            ChangeNotifierProvider<PlayerProvider>.value(value: player),
            ChangeNotifierProvider<PlaybackController>.value(
              value: playback,
            ),
            ChangeNotifierProvider<ReadModeController>.value(
              value: readController,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.dark(),
            home: const Scaffold(body: ReadFocusView()),
          ),
        ),
      );
      await pumpFocusAnimations(tester);

      final mixedLine = find.byWidgetPredicate(
        (widget) =>
            widget is RichText && widget.text.toPlainText().contains('lector'),
        description: 'mixed-language reader line',
      );
      expect(mixedLine, findsOneWidget);
      expectNoDimOpacity(tester, mixedLine);
      final mixedColors = textRunColors(tester.widget<RichText>(mixedLine).text);
      expect(mixedColors, isNotEmpty);
      expect(
        mixedColors.every((color) => color.alpha == 0xFF),
        isTrue,
        reason: 'the mixed source and keyword colors remain fully opaque',
      );

      // Reveal the source/translation stack inside the real mixed renderer so
      // the IPA WidgetSpan and translated sentence are present in the same
      // Focus row as the mixed line.
      await tester.tap(mixedLine);
      await pumpFocusAnimations(tester);
      final ipaRichText = find.descendant(
        of: find.byType(ReadWordIpa),
        matching: find.byType(RichText),
      );
      expect(ipaRichText, findsOneWidget);
      expect(find.text(translation), findsOneWidget);
      expectNoDimOpacity(tester, mixedLine);
      expectNoDimOpacity(tester, ipaRichText);
      expectNoDimOpacity(tester, find.text(translation));

      final rowColor =
          lineDecoration(tester, 1).color ?? Colors.transparent;
      final focusSurface = Color.alphaBlend(rowColor, AppSurfaceTone.base);
      final ipaColors = textRunColors(tester.widget<RichText>(ipaRichText).text);
      expect(ipaColors, isNotEmpty);
      for (final color in ipaColors) {
        final rendered = Color.alphaBlend(color, focusSurface);
        expect(
          ReadBackgroundPalette.contrast(rendered, focusSurface),
          greaterThanOrEqualTo(4.5),
          reason: 'actual IPA stays AA on the current Focus surface',
        );
      }
      final translationText = tester.widget<Text>(find.text(translation));
      final translationForeground =
          translationText.style?.color ?? Colors.white;
      final translationSurface = Color.alphaBlend(
        Colors.white.withValues(alpha: 0.03),
        focusSurface,
      );
      expect(
        ReadBackgroundPalette.contrast(
          Color.alphaBlend(translationForeground, translationSurface),
          translationSurface,
        ),
        greaterThanOrEqualTo(4.5),
        reason: 'actual translated text stays AA on the current Focus surface',
      );
      // Measure the actual Focus render tree after changing each reader
      // palette, not just the palette helper. The Mixed row is still revealed.
      final reader = text as _IpaOverlayTextProvider;
      for (final background in ReadBackground.values) {
        reader.changeTestBackground(background);
        await pumpFocusAnimations(tester);
        expectNoDimOpacity(tester, mixedLine);
        expectNoDimOpacity(tester, ipaRichText);
        final ipaWidget = tester.widget<ReadWordIpa>(find.byType(ReadWordIpa).first);
        final rowSurface = ipaWidget.surface!;
        // After reveal the translation also contains «lector»; the first
        // matching RichText is the mixed paragraph above that translation.
        for (final color in textRunColors(tester.widget<RichText>(mixedLine.first).text)) {
          expect(ReadBackgroundPalette.contrast(
              Color.alphaBlend(color, rowSurface), rowSurface),
              greaterThanOrEqualTo(4.5), reason: '${background.name}: mixed');
        }
        for (final color in textRunColors(tester.widget<RichText>(ipaRichText).text)) {
          expect(ReadBackgroundPalette.contrast(
              Color.alphaBlend(color, rowSurface), rowSurface),
              greaterThanOrEqualTo(4.5), reason: '${background.name}: IPA');
        }
        final actualTranslation = tester.widget<Text>(find.text(translation));
        final actualSurface = Color.alphaBlend(
            Colors.white.withValues(alpha: 0.03), rowSurface);
        expect(ReadBackgroundPalette.contrast(
            Color.alphaBlend(actualTranslation.style!.color!, actualSurface),
            actualSurface), greaterThanOrEqualTo(4.5),
            reason: '${background.name}: translation');
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    timeout: const Timeout(Duration(seconds: 20)),
  );

  test('all-lines TTS completion keeps the last real reading line selected',
      () async {
    final tts = _ControlledTts();
    final text = makeDocument(tts);
    addTearDown(text.dispose);

    final speech = text.speakAllLines(startIndex: 1);
    for (var turn = 0; turn < 10 && tts.spoken.length < 1; turn++) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(tts.spoken, [_lines[1]]);
    expect(text.currentLineIndex, 1);
    expect(text.isLineBeingSpoken(1), isTrue);

    tts.completeSpeech(0);
    for (var turn = 0; turn < 10 && tts.spoken.length < 2; turn++) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(tts.spoken, [_lines[1], _lines[2]]);
    expect(text.currentLineIndex, 2);
    expect(text.isLineBeingSpoken(2), isTrue);

    tts.completeSpeech(1);
    await speech;
    expect(text.isSpeaking, isFalse);
    expect(text.currentLineIndex, 2);
    expect(text.isLineBeingSpoken(2), isFalse);
  }, timeout: const Timeout(Duration(seconds: 20)));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('READ-FOCUS-FIX-001 playback regression', () {
    registerReadFocusPlaybackRegressionTests();
  });
  // Tiền tố giống group Focus để --plain-name vẫn chọn audit, nhưng KHÔNG nằm
  // trong group có setUp/tearDown của playback suite. Hai group riêng giúp
  // translation service và Hive của mỗi suite không ảnh hưởng lẫn nhau.
  group('READ-FOCUS-FIX-001 playback regression / READ-EDGE-AUDIT-001', () {
    read_edge_audit.registerReadEdgeAudit001Tests();
  });
}
