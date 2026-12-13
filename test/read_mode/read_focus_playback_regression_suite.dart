import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:in4up/core/theme/app_theme.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/features/translation/translation_service.dart';
import 'package:in4up/features/tts/tts_service.dart';
import 'package:in4up/features/tts/tts_settings.dart';
import 'package:in4up/models/playback_state.dart';
import 'package:in4up/models/read_background.dart';
import 'package:in4up/models/word_analysis.dart';
import 'package:in4up/providers/player_provider.dart';
import 'package:in4up/providers/text_provider.dart';
import 'package:in4up/screens/read_mode/controllers/read_mode_controller.dart';
import 'package:in4up/screens/read_mode/models/playback_recipe.dart';
import 'package:in4up/screens/read_mode/services/playback_controller.dart';
import 'package:in4up/screens/read_mode/widgets/read_focus_view.dart';
import 'package:in4up/screens/read_mode/widgets/text_line_widget.dart';
import 'package:in4up/services/syntax_highlighter_service.dart';

import '../translation/support/translation_fakes.dart';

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

  TextProvider makeDocument(_ControlledTts tts) {
    final provider = TextProvider(ttsService: tts)..toggleAutoSplit(false);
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
    for (var frame = 0; frame < 10 && tts.spoken.length < count; frame++) {
      await tester.pump();
      await Future<void>.delayed(Duration.zero);
    }
    expect(tts.spoken.length, greaterThanOrEqualTo(count));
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
        await tester.pumpAndSettle();
        final semantics = tester.ensureSemantics();
        addTearDown(semantics.dispose);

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
        await tester.pumpAndSettle();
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
        await tester.pumpAndSettle();
        expect(text.currentLineIndex, 1);
        expect(text.isLineBeingSpoken(1), isFalse);
        expect(_lineContent(_lines[1]), findsOneWidget);
        expect(find.bySemanticsLabel(_lines[1]), findsWidgets);
        expect(lineDecoration(tester, 1).color, selectedDecoration.color);
        expectReadableLine(tester, 1, _lines[1]);
        if (focusMode) expect(focusOpacity(tester, _lines[1]), 1);

        final secondSpeech = text.speakCurrentLine();
        await waitForSpeechCount(tester, tts, 2);
        await tester.pumpAndSettle();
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
        await tester.pumpAndSettle();
        await secondSpeech;
        expect(text.currentLineIndex, 2);
        expect(text.isLineBeingSpoken(2), isTrue);
        expect(_lineContent(_lines[2]), findsOneWidget);
        expectReadableLine(tester, 2, _lines[2]);
        if (focusMode) expect(focusOpacity(tester, _lines[2]), 1);

        tts.completeSpeech(2);
        await thirdSpeech;
        await tester.pumpAndSettle();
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
        await tester.pumpAndSettle();
        expect(playback.isRunning, isTrue);
        expect(player.isPlaying, isTrue);
        expect(_lineContent(_lines[2]), findsOneWidget);
        if (focusMode) expect(focusOpacity(tester, _lines[2]), 1);

        player.setState(
          PlaybackStatus.paused,
          position: const Duration(seconds: 25),
        );
        await tester.pumpAndSettle();
        expect(playback.isRunning, isTrue);
        expect(player.isPlaying, isFalse);
        expect(_lineContent(_lines[2]), findsOneWidget);
        expectReadableLine(tester, 2, _lines[2]);
        if (focusMode) expect(focusOpacity(tester, _lines[2]), 1);

        player.setState(
          PlaybackStatus.playing,
          position: const Duration(seconds: 25),
        );
        await tester.pumpAndSettle();
        expect(player.isPlaying, isTrue);
        expectReadableLine(tester, 2, _lines[2]);
        if (focusMode) expect(focusOpacity(tester, _lines[2]), 1);

        text.setCurrentLine(1);
        playback.startAt(1);
        player.setState(
          PlaybackStatus.playing,
          position: const Duration(seconds: 15),
        );
        await tester.pumpAndSettle();
        expect(text.currentLineIndex, 1);
        expect(_lineContent(_lines[1]), findsOneWidget);
        expectReadableLine(tester, 1, _lines[1]);
        if (focusMode) expect(focusOpacity(tester, _lines[1]), 1);

        playback.complete();
        player.setState(
          PlaybackStatus.completed,
          position: const Duration(seconds: 20),
        );
        await tester.pumpAndSettle();
        expect(playback.isRunning, isFalse);
        expect(text.currentLineIndex, 1);
        expect(_lineContent(_lines[1]), findsOneWidget);
        expect(find.bySemanticsLabel(_lines[1]), findsWidgets);
        expect(lineDecoration(tester, 1).color, isNot(Colors.transparent));
        expectReadableLine(tester, 1, _lines[1]);
        if (focusMode) expect(focusOpacity(tester, _lines[1]), 1);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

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
  });
}
