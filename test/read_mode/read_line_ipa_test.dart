import 'dart:io';

import 'read_background_picker_test.dart' as background_picker;

import 'package:flutter/gestures.dart'
    show kDoubleTapTimeout, kLongPressTimeout;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:in4up/core/language/app_language.dart';
import 'package:in4up/features/translation/glossary/glossary_store.dart';
import 'package:in4up/features/translation/translation_display_mode.dart';
import 'package:in4up/features/translation/translation_toolbar.dart';
import 'package:in4up/features/translation/translation_service.dart';
import 'package:in4up/features/word_lookup/services/word_insight_service.dart';
import 'package:in4up/models/color_mode.dart';
import 'package:in4up/models/read_background.dart';
import 'package:in4up/models/word_color_style.dart';
import 'package:in4up/screens/read_mode/widgets/colored_text_widget.dart';
import 'package:in4up/models/ipa_display_mode.dart';
import 'package:in4up/models/text_item.dart';
import 'package:in4up/models/word_analysis.dart';
import 'package:in4up/providers/player_provider.dart';
import 'package:in4up/providers/text_provider.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:in4up/screens/read_mode/controllers/read_mode_controller.dart';
import 'package:in4up/screens/read_mode/services/playback_controller.dart';
import 'package:in4up/screens/read_mode/sheets/read_selection_sheets.dart';
import 'package:in4up/screens/read_mode/widgets/read_word_ipa.dart';
import 'package:in4up/screens/read_mode/widgets/text_line_widget.dart';
import 'package:in4up/screens/read_mode/widgets/word_tap_plain_text.dart';
import 'package:in4up/screens/read_mode/widgets/word_mini_pop.dart';
import 'package:in4up/services/line_ipa_service.dart';
import 'package:in4up/services/syntax_highlighter_service.dart';
import 'package:in4up/services/storage_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _source = 'cat, an orange cat walks extraordinary distances.';
const _translation = 'Bản dịch thử nghiệm.';
const _repeatedWordIndex = 4;

class _ReaderText extends TextProvider {
  bool showIpa;
  ReadBackground? _background;

  @override
  ReadBackground? get readBackground => _background;

  void changeBackground(ReadBackground value) {
    _background = value;
    notifyListeners();
  }

  void hideIpa() {
    showIpa = false;
    notifyListeners();
  }

  @override
  final bool wordTapBoxes;
  @override
  final TranslationDisplayMode translationDisplayMode;
  final spoken = <String>[];

  _ReaderText(this.showIpa, this.wordTapBoxes, this.translationDisplayMode);

  @override
  final lines = [
    TextItem(id: 'line', content: _source, translation: _translation)
  ];
  @override
  final analyzedLines = [
    SyntaxHighlighterService.tokenizeText(_source)
        .map((word) => AnalyzedWord(word: word, wordType: WordType.noun))
        .toList(),
  ];
  @override
  int get currentLineIndex => 0;
  @override
  double get fontSize => 24;
  @override
  ColorMode get colorMode => ColorMode.cefrLevel;
  @override
  bool get showColorModeDetails => wordTapBoxes;
  @override
  IpaDisplayMode get ipaDisplayMode =>
      showIpa ? IpaDisplayMode.all : IpaDisplayMode.hidden;
  @override
  List<IpaSegment>? lineIpaSegmentsFor(int index) =>
      LineIpaService.buildLineIpaSegments(lines[index].content);
  // Same-language selection keeps the sheet regression independent of engines.
  @override
  AppLanguage get translationTargetLanguage => AppLanguageCatalog.english;
  @override
  AppLanguage get translationSourceLanguage => AppLanguageCatalog.english;
  @override
  bool get translationSourceIsPinned => true;
  @override
  Future<void> speak(String text, {int? lineIndex, String? language}) async {
    spoken.add(text);
  }
}

class _Player extends ChangeNotifier implements PlayerProvider {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Playback extends ChangeNotifier implements PlaybackController {
  @override
  final activeLineNotifier = ValueNotifier(-1);
  @override
  final isSourceNotifier = ValueNotifier(true);
  @override
  void dispose() {
    activeLineNotifier.dispose();
    isSourceNotifier.dispose();
    super.dispose();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ColorReader extends _ReaderText {
  _ColorReader() : super(false, true, TranslationDisplayMode.hidden);
  WordColorStyle style = WordColorStyle.fill;
  @override
  WordColorStyle get wordColorStyle => style;
  void changeStyle(WordColorStyle next) {
    style = next;
    notifyListeners();
  }
}

class _ReaderController extends ChangeNotifier implements ReadModeController {
  @override
  int getLineStartOffset(int lineIndex) => 0;
  @override
  void removeFloatingMenu() {}
  @override
  void showFloatingMenu(OverlayEntry entry, BuildContext context) =>
      entry.dispose();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Vocab extends ChangeNotifier implements VocabularyProvider {
  @override
  bool hasWord(String word) => false;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Finder _ipa(String text) => find.descendant(
      of: find.byType(ReadWordIpa),
      matching: find.text(text, findRichText: true),
    );

Finder _sourceWord(String text) => find.descendant(
      of: find.byType(TextLineWidget),
      matching: find.text(text, findRichText: true),
    );

Future<void> _setLineHeight(
    WidgetTester tester, _ReaderText tp, double height) async {
  // Hive writes must finish on the real async clock; otherwise closing the
  // box in tearDownAll can wait forever on I/O created inside fake async.
  await tester.runAsync(() async {
    tp.setReaderLineHeight(height);
    await Hive.box('settings').flush();
  });
  await tester.pumpAndSettle();
}

Future<void> _mount(WidgetTester tester, _ReaderText tp) async {
  final pp = _Player();
  final playback = _Playback();
  final vocab = _Vocab();
  final controller = _ReaderController();
  final scroll = ScrollController();
  addTearDown(() {
    tp.dispose();
    pp.dispose();
    playback.dispose();
    vocab.dispose();
    controller.dispose();
    scroll.dispose();
  });
  await tester.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider<TextProvider>.value(value: tp),
      ChangeNotifierProvider<PlayerProvider>.value(value: pp),
      ChangeNotifierProvider<PlaybackController>.value(value: playback),
      ChangeNotifierProvider<ReadModeController>.value(value: controller),
      ChangeNotifierProvider<VocabularyProvider>.value(value: vocab),
    ],
    child: MaterialApp(
      theme: ThemeData.dark(),
      home: Scaffold(
        body: Center(
          child: MediaQuery.withClampedTextScaling(
            minScaleFactor: 1.5,
            child: SingleChildScrollView(
              controller: scroll,
              child: SizedBox(
                width: 320,
                child: TextLineWidget(index: 0, scrollController: scroll),
              ),
            ),
          ),
        ),
      ),
    ),
  ));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('READ-BG-001 picker', background_picker.main);
  late Directory storage;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    storage = await Directory.systemTemp.createTemp('read_ipa_test_');
    Hive.init(storage.path);
    await Hive.openBox('settings');
    // The translation-line widget initializes the singleton even when hidden.
    // Open its storage outside the widget test's fake async clock.
    TranslationService();
    await GlossaryStore().ensureInit();
  });
  tearDownAll(() async {
    await Hive.close();
    await storage.delete(recursive: true);
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    LineIpaService.clearCache();
    LineIpaService.wordIpaOverride = (word) => switch (word) {
          'cat' => 'kæt',
          'an' => 'æn',
          'orange' => 'ɒrɪndʒ',
          'walks' => 'wɔks',
          'extraordinary' => 'ɪkstrɔːrdɪnəri',
          'distances' => 'dɪstənsɪz',
          _ => null,
        };
    WordInsightService.dictionaryLookupOverride = (_) async => [];
    WordInsightService.onlineLookupOverride = (_) async => null;
    WordInsightService.offlineIpaOverride = (_) async => null;
    WordInsightService.offlineMeaningOverride = (_) => 'Test definition';
    WordInsightService.targetLanguageOverride = () => 'VI';
  });
  tearDown(() {
    WordMiniPop.dismiss();
    WordInsightService.resetForTest();
    LineIpaService.wordIpaOverride = null;
    LineIpaService.clearCache();
  });

  for (final boxes in [false, true]) {
    testWidgets('READ-BG-001 IPA meets contrast on actual surface, boxes=$boxes',
        (tester) async {
      final tp = _ReaderText(true, boxes, TranslationDisplayMode.hidden);
      await _mount(tester, tp);
      for (final mode in ReadBackground.values) {
        tp.changeBackground(mode);
        await tester.pumpAndSettle();
        final words = tester.widgetList<ReadWordIpa>(find.byType(ReadWordIpa)).toList();
        expect(words, isNotEmpty);
        for (final word in words) {
          expect(word.palette, isNotNull);
          expect(word.surface, isNotNull);
        }
        for (final rich in tester.widgetList<RichText>(find.descendant(
          of: find.byType(ReadWordIpa), matching: find.byType(RichText),
        ))) {
          void check(InlineSpan span) {
            if (span is! TextSpan) return;
            final color = span.style?.color;
            if (color != null) {
              final ancestor = tester.widget<ReadWordIpa>(find.ancestor(
                of: find.byWidget(rich), matching: find.byType(ReadWordIpa),
              ).first);
              expect(ReadBackgroundPalette.contrast(color, ancestor.surface!),
                  greaterThanOrEqualTo(4.49));
            }
            span.children?.forEach(check);
          }
          check(rich.text);
        }
      }
    });
  }

  testWidgets('READ-BG-001 mixed 80/20 uses readable foreground in both directions',
      (tester) async {
    for (final mode in ReadBackground.values) {
      final palette = ReadBackgroundPalette.resolve(mode,
          systemBrightness: Brightness.light, seed: Colors.blue)!;
      for (final inverse in [false, true]) {
        await tester.pumpWidget(MaterialApp(home: Scaffold(
          backgroundColor: palette.surface,
          body: TranslationLineDisplay(
            originalText: 'Sáng nay thằng bé vẫn bước ra khỏi chăn ấm.',
            translatedText: 'The boy still steps out of the warm blanket.',
            displayMode: TranslationDisplayMode.mixed8020,
            originalWidget: const Text('original fallback'),
            mixed8020Inverse: inverse,
            mixedBaseColor: palette.readable(palette.text),
            mixedKeywordColor: palette.readable(Colors.teal),
          ),
        )));
        final text = tester.widget<Text>(find.textContaining(inverse ? 'blanket' : 'chăn'));
        final root = text.textSpan! as TextSpan;
        expect(root.children, isNotEmpty);
        for (final span in root.children!.cast<TextSpan>()) {
          final color = span.style!.color!;
          expect(ReadBackgroundPalette.contrast(color, palette.surface),
              greaterThanOrEqualTo(4.49));
        }
      }
    }
  });

  testWidgets('READ-BG-001 recolours the live word line without replacing it',
      (tester) async {
    final tp = _ReaderText(false, false, TranslationDisplayMode.hidden);
    await _mount(tester, tp);
    await tester.pumpAndSettle();
    final finder = find.byType(WordTapPlainText);
    final before = tester.widget<WordTapPlainText>(finder);
    expect(before.textColor, Colors.white);
    final element = tester.element(finder);
    tp.changeBackground(ReadBackground.sepia);
    await tester.pumpAndSettle();
    final after = tester.widget<WordTapPlainText>(finder);
    expect(after.textColor, isNot(Colors.white));
    expect(tester.element(finder), same(element));
    expect(after.content, before.content);
    expect(tester.takeException(), isNull);
  });

  // READ-COLOR-004: this file is run explicitly by App Analyze's Read IPA
  // step, so the new render/gesture checks cannot silently miss CI.
  testWidgets('READ-COLOR-004 groups backgrounds without changing word layout',
      (tester) async {
    final tp = _ColorReader();
    await _mount(tester, tp);
    await tester.pumpAndSettle();
    final renderer = tester.renderObject<RenderReadColorWrap>(
        find.byType(ReadColorWrap));
    final painted = renderer.colorRuns.where((run) => run.background.a > 0);
    expect(painted.length, lessThan(tp.analyzedLines.first.length));
    expect(painted.map((run) => run.background).toSet().length, 1);
    final before = tester.getRect(_sourceWord('orange'));
    tp.changeStyle(WordColorStyle.textOnly);
    await tester.pumpAndSettle();
    expect(tester.getRect(_sourceWord('orange')), before);
    expect(renderer.colorRuns.every((run) => run.background.a == 0), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('READ-COLOR-004 long-press drag crosses shared color runs',
      (tester) async {
    final tp = _ColorReader();
    await _mount(tester, tp);
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(
        tester.getCenter(_sourceWord('cat').first));
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
    expect(tp.selectedTextInfo, isNotNull);
    await gesture.moveTo(tester.getCenter(_sourceWord('orange')));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tp.selectedTextInfo!.text, contains('orange'));
    expect(tp.selectedTextInfo!.text, startsWith('cat'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('READ-COLOR-004 normal vertical drag still scrolls the page',
      (tester) async {
    final tp = _ColorReader();
    final scroll = ScrollController();
    addTearDown(tp.dispose);
    addTearDown(scroll.dispose);
    await tester.pumpWidget(ChangeNotifierProvider<TextProvider>.value(
      value: tp,
      child: MaterialApp(home: Scaffold(body: SingleChildScrollView(
        controller: scroll,
        child: Column(children: [
          ColoredTextWidget(words: tp.analyzedLines.first, fontSize: 24,
              colorMode: ColorMode.cefrLevel, lineIndex: 0),
          const SizedBox(height: 1800),
        ]),
      ))),
    ));
    await tester.pumpAndSettle();
    await tester.drag(find.text('orange'), const Offset(0, -160));
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(0));
    expect(tp.selectedTextInfo, isNull);
    expect(tester.takeException(), isNull);
  });

  for (final direction in TextDirection.values) {
    testWidgets('READ-COLOR-004 wraps one long color run, $direction',
        (tester) async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: 130, child: ReadColorWrap(
          alignment: WrapAlignment.center,
          textDirection: direction,
          backgrounds: List.filled(6, Colors.blue),
          outlines: List.filled(6, null),
          children: List.generate(6, (i) => SizedBox(
              key: ValueKey('run-word-$i'), width: 50, height: 48)),
        )),
      ))));
      final renderer = tester.renderObject<RenderReadColorWrap>(
          find.byType(ReadColorWrap));
      expect(renderer.colorRuns.length, 3);
      expect(renderer.colorRuns.every((run) => run.rect.width == 103), isTrue);
      expect(tester.getTopLeft(find.byKey(const ValueKey('run-word-2'))).dy,
          greaterThan(tester.getTopLeft(
              find.byKey(const ValueKey('run-word-0'))).dy));
      expect(tester.takeException(), isNull);
    });
  }

  test('reader spacing survives closing and reopening settings storage', () async {
    final tp = _ReaderText(false, false, TranslationDisplayMode.hidden);
    tp.setReaderLineHeight(2.3);
    await Hive.box('settings').flush();
    tp.dispose();
    await Hive.box('settings').close();
    await Hive.openBox('settings');
    expect(StorageService().getReaderLineHeight(), 2.3);
  }, timeout: const Timeout(Duration(seconds: 30)));

  for (final ipa in [false, true]) {
    for (final boxes in [false, true]) {
      testWidgets('spacing updates layout immediately, IPA=$ipa, boxes=$boxes',
          (tester) async {
        final tp = _ReaderText(ipa, boxes, TranslationDisplayMode.hidden);
        await _mount(tester, tp);
        final line = find.byType(TextLineWidget);
        final initialHeight = tester.getSize(line).height;

        // Exercise the real setter -> Selector -> renderer, not just the
        // slider preview. Inline IPA and word boxes have separate layouts.
        await _setLineHeight(tester, tp, 2.6);
        final expandedHeight = tester.getSize(line).height;
        expect(expandedHeight, greaterThan(initialHeight));

        await _setLineHeight(tester, tp, 1.2);
        expect(tester.getSize(line).height, lessThan(initialHeight));

        // Leaving the reader and rendering a fresh tree must also use the
        // saved setting, rather than returning to a hard-coded 1.6.
        await _setLineHeight(tester, tp, 2.6);
        await tester.pumpWidget(const SizedBox.shrink());
        final reopened = _ReaderText(ipa, boxes, TranslationDisplayMode.hidden);
        await _setLineHeight(
            tester, reopened, StorageService().getReaderLineHeight());
        await _mount(tester, reopened);
        await tester.pumpAndSettle();
        expect(tester.getSize(line).height, closeTo(expandedHeight, 0.01));
        await tester.pumpWidget(const SizedBox.shrink());
        expect(tester.takeException(), isNull);
      }, timeout: const Timeout(Duration(seconds: 30)));
    }
  }

  // I4U-20-80: Trộn 80/20 thay dòng bằng văn bản trộn (IPA thuộc dòng
  // nguyên bản — chỉ hiện khi bật tiết lộ), nên không nằm trong vòng lặp
  // IPA on/off này.
  for (final mode in TranslationDisplayMode.values
      .where((m) => m != TranslationDisplayMode.mixed8020)) {
    for (final boxes in [false, true]) {
      testWidgets('IPA on/off, ${mode.name}, boxes=$boxes', (tester) async {
        final tp = _ReaderText(true, boxes, mode);
        await _mount(tester, tp);
        expect(
            find.text(_translation),
            mode == TranslationDisplayMode.hidden
                ? findsNothing
                : findsOneWidget);
        expect(find.byType(ReadWordIpa), findsNWidgets(7));

        final secondCat = _sourceWord('cat').at(1);
        final secondIpa = _ipa('kæt').at(1);
        final wordRect = tester.getRect(secondCat);
        final ipaRect = tester.getRect(secondIpa);
        expect(wordRect.top,
            greaterThan(tester.getTopLeft(_sourceWord('cat').first).dy),
            reason: 'the second cat must wrap onto a later run');
        expect(ipaRect.top, closeTo(wordRect.bottom + (boxes ? 1 : 1.5), 1));
        expect(ipaRect.center.dx, closeTo(wordRect.center.dx, 1));
        expect(tester.getRect(_ipa('ɪkstrɔːrdɪnəri')).width, lessThan(320));
        expect(tester.takeException(), isNull);

        // Touching either tier opens the real quick dictionary pop for the
        // second occurrence, not the first word that shares its pronunciation.
        await tester.tap(secondIpa);
        // The existing box-mode line-action double tap defers single taps.
        await tester.pump(boxes ? kDoubleTapTimeout : Duration.zero);
        expect(tp.spoken, ['cat']);
        var pop = tester.widget<WordMiniPop>(find.byType(WordMiniPop));
        expect(pop.wordIndex, _repeatedWordIndex);
        expect(pop.phraseCandidates, contains('orange cat'));
        expect(pop.phraseCandidates, contains('cat walks'));
        expect(pop.anchorRect!.contains(wordRect.center), isTrue);
        expect(pop.anchorRect!.contains(ipaRect.center), isTrue);
        WordMiniPop.dismiss();
        await tester.pump();

        tp.hideIpa();
        await tester.pump();
        expect(find.byType(ReadWordIpa), findsNothing);
        if (boxes) {
          await tester.tap(_sourceWord('an'));
        } else {
          final paragraph = tester.renderObject<RenderParagraph>(
            _sourceWord(_source),
          );
          final start = _source.indexOf('an');
          final target = paragraph
              .getBoxesForSelection(
                TextSelection(baseOffset: start, extentOffset: start + 2),
              )
              .first
              .toRect()
              .center;
          await tester.tapAt(paragraph.localToGlobal(target));
        }
        await tester.pump(boxes ? kDoubleTapTimeout : Duration.zero);
        expect(tp.spoken, ['cat', 'an']);
        pop = tester.widget<WordMiniPop>(find.byType(WordMiniPop));
        expect(pop.wordIndex, 2);
        WordMiniPop.dismiss();
        await tester.pumpWidget(const SizedBox.shrink());
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets(
      'double tap on a wrapped source word still opens line translation',
      (tester) async {
    final tp = _ReaderText(true, false, TranslationDisplayMode.stackedBelow);
    await _mount(tester, tp);
    final sourceWord = _sourceWord('cat').at(1);
    await tester.tap(sourceWord);
    await tester.pump();
    expect(tp.spoken, ['cat']);
    await tester.tap(sourceWord);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(tp.spoken, ['cat', _source]);
    expect(find.byType(WordMiniPop), findsNothing);
    final sheet = tester.widget<ReadSelectionTranslateSheet>(
      find.byType(ReadSelectionTranslateSheet),
    );
    expect(sheet.text, _source);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  for (final boxes in [false, true]) {
    testWidgets('hold + drag from IPA across a wrapped run, boxes=$boxes',
        (tester) async {
      final tp = _ReaderText(true, boxes, TranslationDisplayMode.sideBySide);
      await _mount(tester, tp);
      final gesture =
          await tester.startGesture(tester.getCenter(_ipa('kæt').at(1)));
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      expect(tp.selectedText, 'cat');
      expect(tp.selectedTextInfo!.startOffset, _source.lastIndexOf('cat'));
      await gesture.moveTo(tester.getCenter(_ipa('wɔks')));
      await tester.pump();
      await gesture.up();
      expect(tp.selectedText, 'cat walks');
      expect(tp.selectedTextInfo!.endOffset, _source.indexOf(' extraordinary'));
      expect(tp.spoken, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    });
  }
}
