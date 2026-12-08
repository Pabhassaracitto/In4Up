import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/models/word_analysis.dart';
import 'package:in4up/features/grammar/models/grammar_category.dart';
import 'package:in4up/features/grammar/models/grammar_palette.dart';
import 'package:in4up/features/grammar/models/grammar_highlight_settings.dart';
import 'package:in4up/features/grammar/services/grammar_analysis_service.dart';
import 'package:in4up/features/grammar/services/grammar_lexicon_service.dart';
import 'package:in4up/features/grammar/services/grammar_style_mapper.dart';
import 'package:in4up/features/grammar/widgets/grammar_legend_bar.dart';
import 'package:in4up/services/syntax_highlighter_service.dart';

void main() {
  final lexicon = GrammarLexiconService.instance;
  final syntax = SyntaxHighlighterService.instance;
  setUp(() { lexicon.clear(); syntax.clearCache(); });
  tearDown(() { lexicon.clear(); syntax.clearCache(); });

  group('Read POS quality regression corpus (authored, not a benchmark claim)', () {
    for (final pair in <String, WordType>{
      'friendly': WordType.adjective, 'lovely': WordType.adjective,
      'private': WordType.adjective, 'delicate': WordType.adjective,
      'thing': WordType.noun, 'ceiling': WordType.noun,
      'something': WordType.pronoun, 'nothing': WordType.pronoun,
      'family': WordType.noun, 'morning': WordType.noun,
      'studied': WordType.verb, 'stopped': WordType.verb,
      'running': WordType.verb, // registered root + double-consonant morphology
      'written': WordType.verb, 'went': WordType.verb,
      'worked': WordType.verb, 'working': WordType.verb,
      'happily': WordType.adverb, 'carefully': WordType.adverb,
      'xyzzyed': WordType.unknown, 'xyzzyate': WordType.unknown,
      'xyzzyly': WordType.unknown, 'privaté': WordType.unknown,
    }.entries) {
      test('${pair.key} → ${pair.value.name}', () {
        expect(syntax.analyzeWord(pair.key).wordType, pair.value);
      });
    }
    test('derived -ly changes POS, never aliases adjective lemma as a confirmed form', () {
      final result = lexicon.lookup('happily')!;
      expect(result.category, GrammarCategory.adverb);
      expect(result.subCategory, 'derived_adverb');
      expect(result.source, contains('inflection'));
    });
    test('wrong inflection categories rejected and ambiguous roots not first-wins', () {
      lexicon.registerEntries(const [
        GrammarLexiconEntry(normalized: 'florp', category: GrammarCategory.noun),
        GrammarLexiconEntry(normalized: 'dax', category: GrammarCategory.verb),
        GrammarLexiconEntry(normalized: 'daxe', category: GrammarCategory.verb),
      ]);
      expect(lexicon.lookup('florped'), isNull);
      expect(lexicon.lookup('florply'), isNull);
      expect(lexicon.lookup('daxed'), isNull);
    });
    test('bounded context disambiguates book/work/can and infinitival to', () {
      GrammarCategory category(String text, String surface) => grammarCategoryForWord(
        SyntaxHighlighterService.analyzeLine(text).firstWhere((w) => w.word == surface));
      expect(category('the book', 'book'), GrammarCategory.noun);
      expect(category('I book a room', 'book'), GrammarCategory.verb);
      expect(category('the work', 'work'), GrammarCategory.noun);
      expect(category('they work today', 'work'), GrammarCategory.verb);
      expect(category('a can', 'can'), GrammarCategory.noun);
      expect(category('I can swim', 'can'), GrammarCategory.modal);
      expect(category('to study', 'to'), GrammarCategory.particle);
      expect(category('to school', 'to'), GrammarCategory.preposition);
      expect(category('the building', 'building'), GrammarCategory.noun);
      expect(category('They are building a house', 'building'), GrammarCategory.verb);
      expect(category('It is xyzzying', 'xyzzying'), GrammarCategory.unknown);
      expect(category('this book', 'this'), GrammarCategory.determiner);
      expect(category('this is', 'this'), GrammarCategory.pronoun);
      // Punctuation is a boundary, not skipped to force a preceding subject.
      expect(category('I, book', 'book'), GrammarCategory.noun);
    });
    test('curly apostrophes, Unicode surfaces and offsets remain intact', () {
      const source = "😀  He can’t study Việt dhammā.";
      final result = GrammarAnalysisService.instance.analyzeLine(source);
      for (final token in result.tokens) {
        expect(source.substring(token.startOffset, token.endOffset), token.surface);
      }
      expect(result.tokens.firstWhere((t) => t.surface == 'can’t').category, GrammarCategory.modal);
      expect(result.tokens.firstWhere((t) => t.surface == 'Việt').normalized, 'việt');
      expect(lexicon.lookup('cán'), isNull);
    });
    test('full categories and provenance survive copies/cache and grammar analysis', () {
      final first = SyntaxHighlighterService.analyzeLine('They can study.');
      final modal = first.firstWhere((w) => w.word == 'can');
      expect(modal.wordType, WordType.verb); // legacy API intentionally retained
      expect(grammarCategoryForWord(modal), GrammarCategory.modal);
      expect(grammarCategoryForWord(modal.copyWith(isSaved: true)), GrammarCategory.modal);
      expect(modal.grammarSource, isNotEmpty);
      expect(modal.grammarConfidence, greaterThan(0));
      expect(GrammarAnalysisService.instance.analyzeLine('They can study.')
        .tokens.firstWhere((t) => t.surface == 'can').category, GrammarCategory.modal);
      SyntaxHighlighterService.analyzeLine('florplex');
      lexicon.registerFlatCategoryMap(['florplex'], GrammarCategory.noun);
      expect(SyntaxHighlighterService.analyzeLine('florplex').single.wordType, WordType.noun);
    });
    test('both renderer paths retain full categories, real IPA switch targets color setting', () {
      for (final path in ['lib/screens/read_mode/widgets/colored_text_widget.dart',
        'lib/screens/read_mode/widgets/text_line_widget.dart']) {
        expect(File(path).readAsStringSync(), contains('grammarCategoryForWord(word)'));
      }
      final controls = File('lib/screens/read_mode/widgets/read_display_controls.dart').readAsStringSync();
      expect(controls, contains('tp.setIpaColorByType(value)'));
      expect(controls, contains('showIpaColors ? tp.ipaColorByType : null'));
      expect(controls, isNot(contains('tp.setIpaLegendVisible(value)')));
    });
  });

  group('legend and taxonomy palette', () {
    test('all dark categories have different explicit swatches; custom partial palette inherits missing styles', () {
      final dark = GrammarPalettes.byId('classic-dark');
      expect(dark.styles.length, GrammarCategory.values.length);
      expect(dark.styles.values.map((s) => s.colorValue).toSet().length, GrammarCategory.values.length);
      const custom = GrammarPalette(id: 'partial', name: 'Partial', isDark: true, styles: {});
      for (final c in GrammarCategory.values) {
        expect(custom.styleFor(c).color, dark.styleFor(c).color);
      }
      final settings = GrammarHighlightSettings.defaults().copyWith(
        visibleCategories: {}, dimHiddenCategories: false);
      expect(GrammarStyleMapper.resolve(category: GrammarCategory.noun,
        palette: dark, settings: settings, defaultTextColor: Colors.white).foreground,
        Colors.white);
    });
    testWidgets('one-row legend includes hidden categories, names, tooltip and dismiss', (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var dismissed = false;
      GrammarCategory? toggled;
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: GrammarLegendBar(
        settings: GrammarHighlightSettings.defaults(), palette: GrammarPalettes.byId('classic-dark'),
        compact: true, horizontalScroll: true,
        onDismiss: () => dismissed = true, onToggleCategory: (c) => toggled = c,
      ))));
      expect(find.byType(Tooltip), findsNWidgets(GrammarCategory.values.length + 1));
      expect(find.text('Noun'), findsOneWidget);
      expect(find.text('N'), findsOneWidget);
      await tester.ensureVisible(find.text('Noun'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Noun'));
      expect(toggled, GrammarCategory.noun);
      await tester.tap(find.byIcon(Icons.close));
      expect(dismissed, isTrue);
      expect(tester.takeException(), isNull);
    });
  });
}
