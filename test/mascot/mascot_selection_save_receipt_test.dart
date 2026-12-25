import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/l10n/app_localizations.dart';
import 'package:in4up/models/vocab_context.dart';
import 'package:in4up/models/vocabulary_type.dart';
import 'package:in4up/models/word_entry.dart';
import 'package:in4up/providers/vocabulary_bridge.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:in4up/widgets/selection_save_sheet.dart';
import 'package:provider/provider.dart';

/// Tests the public editor's receipt boundary, without filesystem/cloud IO.
class _Vocabulary extends VocabularyProvider {
  int writes = 0;
  VocabContext? savedContext;
  @override
  WordEntry addWithAutoClassify({
    required String text,
    String meaning = '',
    String? phonetic,
    String? phoneticSource,
    VocabContext? context,
    VocabularyType? forceType,
    String language = 'en',
    String? topic,
    String? canonicalText,
    bool applyTypeToExisting = false,
    bool forceIndependent = false,
  }) {
    writes++;
    savedContext = context;
    return WordEntry(id: 'saved', word: canonicalText ?? text, meaning: meaning, example: text);
  }
}

void main() {
  Future<void> open(
    WidgetTester tester,
    _Vocabulary vocabulary, {
    required bool Function() current,
    required ValueChanged<int> onSaved,
    String text = 'selected words',
    VocabContext? source,
  }) async {
    await tester.binding.setSurfaceSize(const Size(500, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    VocabularyBridge.init(vocabulary);
    await tester.pumpWidget(
      ChangeNotifierProvider<VocabularyProvider>.value(
        value: vocabulary,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          theme: ThemeData.dark(),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                child: const Text('open'),
                onPressed: () => SelectionSaveSheet.show(
                  context,
                  text: text,
                  sourceLabel: 'Trang chủ',
                  contextBuilder: (_) => source!,
                  canCommit: current,
                  onSaved: onSaved,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('dismissal has no save receipt', (tester) async {
    final vocabulary = _Vocabulary();
    final receipts = <int>[];
    await open(tester, vocabulary, current: () => true, onSaved: receipts.add);
    Navigator.of(tester.element(find.byType(SelectionSaveSheetView))).pop();
    await tester.pumpAndSettle();
    expect(receipts, isEmpty);
    expect(vocabulary.writes, 0);
    vocabulary.dispose();
  });

  testWidgets(
    'expired live turn blocks commit even in an already-open editor',
    (tester) async {
      final vocabulary = _Vocabulary();
      var current = true;
      final receipts = <int>[];
      await open(
        tester,
        vocabulary,
        current: () => current,
        onSaved: receipts.add,
      );
      current = false;
      await tester.tap(find.byType(FilledButton));
      await tester.pump();
      expect(vocabulary.writes, 0);
      expect(receipts, isEmpty);
      expect(find.byType(SelectionSaveSheetView), findsOneWidget);
      vocabulary.dispose();
    },
  );

  testWidgets(
    'accepted write emits one receipt with original PDF source evidence',
    (tester) async {
      final vocabulary = _Vocabulary();
      final receipts = <int>[];
      final source = VocabContext.fromPdf(
        fileName: 'Book',
        page: 2,
        surroundingText: 'selected words',
        pdfPath: '/book.pdf',
        pageIndexHint: 1,
        textStartOffset: 5,
        textEndOffset: 19,
        anchorText: 'selected words',
      );
      await open(
        tester,
        vocabulary,
        current: () => true,
        onSaved: receipts.add,
        source: source,
      );
      expect(find.text('Trang chủ', findRichText: true), findsOneWidget);
      expect(find.text('Home', findRichText: true), findsNothing);
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(vocabulary.writes, 1);
      expect(receipts, [1]);
      expect(vocabulary.savedContext, same(source));
      expect(find.byType(SelectionSaveSheetView), findsNothing);
      expect(tester.takeException(), isNull);
      vocabulary.dispose();
    },
  );
}
