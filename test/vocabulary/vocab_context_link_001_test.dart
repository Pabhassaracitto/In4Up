import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:in4up/l10n/app_localizations.dart';
import 'package:in4up/models/review_topic_scope.dart';
import 'package:in4up/models/vocab_context.dart';
import 'package:in4up/models/vocabulary_type.dart';
import 'package:in4up/models/word_entry.dart';
import 'package:in4up/providers/vocabulary_bridge.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:in4up/screens/memory_mode/models/memory_item.dart';
import 'package:in4up/screens/memory_mode/models/memory_topic_filter.dart';
import 'package:in4up/services/vocabulary/vocab_context_link.dart';
import 'package:in4up/widgets/selection_save_sheet.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const sentence = 'The careful gardener planted flowers in the garden.';

void main() {
  // Hive ghi đĩa thật. Binding giả lập thời gian không giao Future đó,
  // sheet không đóng và Hive.close treo cổng (exit 124).
  LiveTestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;

  setUpAll(() async {
    root = await Directory.systemTemp.createTemp('vocab-context-link-');
    Hive.init(root.path);
    await VocabularyProvider.ensureBoxOpen();
    final settings = await Hive.openBox('settings');
    await settings.put('ipa_save_source', 'off');
  });

  tearDownAll(() async {
    try {
      await Hive.close().timeout(const Duration(seconds: 15));
    } on TimeoutException {
      // Không để một lượt ghi kẹt nuốt cả job.
    }
    try {
      if (root.existsSync()) await root.delete(recursive: true);
    } catch (_) {}
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    if (!Hive.isBoxOpen('vocabulary_v2')) {
      await Hive.openBox<String>('vocabulary_v2');
    }
    await Hive.box<String>('vocabulary_v2').clear();
    if (Hive.isBoxOpen('vocabulary_form_link_ops_v1')) {
      await Hive.box<String>('vocabulary_form_link_ops_v1').clear();
    }
  });

  group('VOCAB-CONTEXT-LINK-001 suggestions do not invent meaning or position', () {
    test('a single word has nothing to bulk-save', () {
      expect(VocabContextLink.suggest('garden'), isEmpty);
    });

    test('stopwords are not suggested and a repeated word has no offset', () {
      const ambiguous = 'The cat saw the cat.';
      final spans = VocabContextLink.suggest(ambiguous);
      final keys = spans.map(VocabContextLink.selectionKey).toSet();
      expect(keys.contains('the'), isFalse);
      expect(keys.contains('cat'), isTrue);
      final cat = spans.firstWhere(
        (span) => VocabContextLink.selectionKey(span) == 'cat',
      );
      expect(cat.hasLocatedRange, isFalse, reason: 'two occurrences — do not pick one');
      final saw = spans.firstWhere(
        (span) => VocabContextLink.selectionKey(span) == 'saw',
      );
      expect(saw.hasLocatedRange, isTrue);
      expect(ambiguous.substring(saw.startOffset!, saw.endOffset!), 'saw');
    });

    test('source offsets are copied only when the parent range really covers the sentence', () {
      final span = VocabContextLink.suggest(sentence)
          .firstWhere((item) => VocabContextLink.selectionKey(item) == 'garden');
      expect(span.hasLocatedRange, isTrue);

      final missing = VocabContextLink.contextForRelated(
        sentence: sentence,
        span: span,
        parent: VocabContext.fromPdf(
          fileName: 'Book.pdf',
          page: 4,
          surroundingText: sentence,
          pdfPath: '/tmp/missing-book.pdf',
          anchorText: sentence,
        ),
      );
      expect(missing.surroundingText, sentence);
      expect(missing.sourceName, 'Book.pdf');
      expect(missing.sourceRef, '/tmp/missing-book.pdf');
      expect(missing.pageOrPosition, 'trang 4');
      expect(missing.textStartOffset, isNull);
      expect(missing.textEndOffset, isNull);
      expect(missing.rectHint, isNull);
      expect(missing.sourceSpans, isEmpty);

      final ranged = VocabContext.fromStory(
        storyTitle: 'Lesson',
        lineIndex: 2,
        surroundingText: sentence,
        sourceRef: '/tmp/lesson.txt',
        sourceRefType: 'localText',
        anchorText: sentence,
        textStartOffset: 10,
        textEndOffset: 10 + sentence.length,
      );
      final located = VocabContextLink.contextForRelated(
        sentence: sentence,
        span: span,
        parent: ranged,
      );
      expect(located.textStartOffset, 10 + span.startOffset!);
      expect(located.textEndOffset, 10 + span.endOffset!);
      expect(located.textStartOffset! >= ranged.textStartOffset!, isTrue);
      expect(located.textEndOffset! <= ranged.textEndOffset!, isTrue);
      expect(located.anchorText, 'garden');
      expect(located.lineIndexHint, 2);
      expect(located.sourceRef, '/tmp/lesson.txt');

      final unrelated = VocabContextLink.contextForRelated(
        sentence: sentence,
        span: span,
        parent: ranged.copyWith(
          anchorText: 'some other selection',
          surroundingText: 'a different line',
        ),
      );
      expect(unrelated.textStartOffset, isNull);
      expect(unrelated.surroundingText, sentence);
      expect(unrelated.sourceRef, '/tmp/lesson.txt');
    });

    test('no parent context does not invent a page or offset', () {
      final span = const VocabRelatedSpan(text: 'hoa', type: VocabularyType.word);
      final ctx = VocabContextLink.contextForRelated(
        sentence: 'Người trồng hoa.',
        span: span,
        parent: null,
      );
      expect(ctx.sourceType, 'manual');
      expect(ctx.sourceRef, isNull);
      expect(ctx.pageOrPosition, isNull);
      expect(ctx.textStartOffset, isNull);
      expect(ctx.surroundingText, 'Người trồng hoa.');
    });

    test('inaccessible source copy keeps the sentence', () {
      expect(
        VocabContextLink.unavailableSourceMessage('pdfPath'),
        contains('Câu đã lưu vẫn được giữ'),
      );
      expect(
        VocabContextLink.unavailableSourceMessage('localText'),
        isNot(contains('đã xoá')),
      );
    });

    test('suggester does not reach the network', () {
      final src = File('lib/services/vocabulary/vocab_context_link.dart')
          .readAsStringSync();
      expect(src.contains('http'), isFalse);
      expect(src.contains('DictionaryService'), isFalse);
    });

    test('PDF, Web and Read save sheets still pass a real source builder', () {
      const callers = <String, String>{
        'lib/features/pdf_reader/pdf_reader_screen.dart': 'VocabContext.fromPdf',
        'lib/features/web_reader/web_reader_screen.dart': 'buildSelectionContext',
        'lib/screens/read_mode/sheets/word_actions_sheet.dart': 'VocabContext.fromStory',
      };
      for (final entry in callers.entries) {
        final src = File(entry.key).readAsStringSync();
        expect(src.contains('SelectionSaveSheet.show'), isTrue, reason: entry.key);
        expect(src.contains('contextBuilder:'), isTrue, reason: entry.key);
        expect(src.contains(entry.value), isTrue, reason: entry.key);
      }
      final floating = File('lib/screens/read_mode/widgets/floating_text_actions.dart')
          .readAsStringSync();
      final quick = floating.split('Future<bool> _saveQuick').last.split('void _saveFull').first;
      expect(quick.contains('linkSelectedRelatedWords'), isFalse,
          reason: 'lưu nhanh không tự lưu từ liên quan');
      expect(floating.contains('linkSelectedRelatedWords'), isTrue,
          reason: 'lưu đủ phải cho chọn từ liên quan');
    });
  });

  group('VOCAB-CONTEXT-LINK-001 store', () {
    late VocabularyProvider provider;

    setUp(() {
      provider = VocabularyProvider();
      VocabularyBridge.init(provider);
    });

    tearDown(() async {
      if (!Hive.isBoxOpen('vocabulary_v2')) {
        await Hive.openBox<String>('vocabulary_v2');
      }
      provider.dispose();
    });

    VocabRelatedSpan spanNamed(String key) {
      return VocabContextLink.suggest(sentence).firstWhere(
        (span) => VocabContextLink.selectionKey(span) == key,
      );
    }

    Future<void> persist() async {
      expect(await provider.flushPendingWordSaves(), isTrue);
    }

    test('none selected stores only the sentence', () async {
      final parent = provider.addWithAutoClassify(
        text: sentence,
        forceType: VocabularyType.sentence,
        forceIndependent: true,
        language: 'en',
        context: VocabContext.manual(note: sentence),
      );
      final linked = provider.linkSelectedRelatedWords(
        parentId: parent.id,
        sentence: sentence,
        selected: const [],
      );
      await persist();
      expect(linked, isEmpty);
      expect(parent.childIds, isEmpty);
      expect(provider.allWords, [parent]);
    });

    test('one, many, existing word, language and topic survive restart', () async {
      final existing = provider.addWithAutoClassify(
        text: 'garden',
        meaning: 'khu vườn cũ',
        language: 'en',
      );
      existing.understandData.repetitions = 4;
      existing.understandData.interval = 12;
      existing.personalNotes = 'ghi chú cũ';
      provider.updateNotes(existing.id, 'ghi chú cũ');
      final history = existing.understandData.toJson();
      final parentContext = VocabContext.fromStory(
        storyTitle: 'Lesson',
        lineIndex: 1,
        surroundingText: sentence,
        sourceRef: '/tmp/lesson.txt',
        sourceRefType: 'localText',
        anchorText: sentence,
        textStartOffset: 8,
        textEndOffset: 8 + sentence.length,
      );
      final parent = provider.addWithAutoClassify(
        text: sentence,
        forceType: VocabularyType.sentence,
        forceIndependent: true,
        language: 'vi',
        topic: 'vuon',
        context: parentContext,
      );
      final linked = provider.linkSelectedRelatedWords(
        parentId: parent.id,
        sentence: sentence,
        selected: [spanNamed('flowers'), spanNamed('garden'), spanNamed('planted')],
        parentContext: parentContext,
        language: 'vi',
        topic: 'vuon',
      );
      await persist();
      expect(linked, hasLength(3));
      expect(parent.childIds, hasLength(3));
      expect(existing.id, isNot(parent.id));
      expect(existing.meaning, 'khu vườn cũ');
      expect(existing.personalNotes, 'ghi chú cũ');
      expect(existing.understandData.toJson(), history);
      expect(existing.parentIds, contains(parent.id));
      expect(existing.topics, contains('vuon'));
      expect(existing.languages, contains('vi'));
      final gardenCtx = existing.contexts.last;
      expect(gardenCtx.surroundingText, sentence);
      expect(gardenCtx.textStartOffset, isNotNull);
      expect(gardenCtx.sourceRef, '/tmp/lesson.txt');
      final flowers = provider.allWords.firstWhere((word) => word.word == 'flowers');
      expect(flowers.meaning, isEmpty);
      expect(flowers.parentIds, contains(parent.id));
      expect(flowers.topics, ['vuon']);

      provider.linkSelectedRelatedWords(
        parentId: parent.id,
        sentence: sentence,
        selected: [spanNamed('garden')],
        parentContext: parentContext,
        language: 'vi',
        topic: 'vuon',
      );
      await persist();
      expect(provider.allWords.where((word) => word.word.toLowerCase() == 'garden'), hasLength(1));
      expect(existing.contexts.where((ctx) => ctx.surroundingText == sentence), hasLength(1));
      expect(existing.understandData.repetitions, 4);

      final reloaded = VocabularyProvider();
      await reloaded.loadData();
      final again = reloaded.allWords.firstWhere((word) => word.id == existing.id);
      final parentAgain = reloaded.allWords.firstWhere((word) => word.id == parent.id);
      expect(again.meaning, 'khu vườn cũ');
      expect(again.understandData.repetitions, 4);
      expect(again.understandData.interval, 12);
      expect(again.personalNotes, 'ghi chú cũ');
      expect(again.parentIds, contains(parent.id));
      expect(parentAgain.childIds, contains(existing.id));
      expect(again.contexts.any((ctx) => ctx.surroundingText == sentence), isTrue);
      expect(reloaded.allWords.where((word) => word.word == sentence), hasLength(1));
      reloaded.dispose();
    });

    test('PDF, Web and story contexts keep source and drop missing offsets', () async {
      final pdf = VocabContext.fromPdf(
        fileName: 'Book.pdf',
        page: 3,
        surroundingText: sentence,
        pdfPath: '/tmp/missing-book.pdf',
        anchorText: sentence,
      );
      final web = VocabContext.fromWeb(
        url: 'https://example.org/lesson',
        pageTitle: 'Lesson',
        surroundingText: sentence,
        anchorText: sentence,
      );
      final story = VocabContext.fromStory(
        storyTitle: 'Read',
        lineIndex: 4,
        surroundingText: sentence,
        sourceRef: '/tmp/read.txt',
        sourceRefType: 'localText',
        anchorText: sentence,
        textStartOffset: 4,
        textEndOffset: 4 + sentence.length,
      );
      for (final parentContext in [pdf, web, story]) {
        final parent = provider.addWithAutoClassify(
          text: '${parentContext.sourceType}:$sentence',
          forceType: VocabularyType.sentence,
          forceIndependent: true,
          context: parentContext,
        );
        final linked = provider.linkSelectedRelatedWords(
          parentId: parent.id,
          sentence: sentence,
          selected: [spanNamed('planted')],
          parentContext: parentContext,
          language: 'en',
        );
        expect(await provider.flushPendingWordSaves(entryIds: [
          parent.id,
          ...linked.map((item) => item.id),
        ]), isTrue);
        final planted = linked.single;
        expect(planted.contexts.last.surroundingText, sentence);
        expect(planted.contexts.last.sourceType, parentContext.sourceType);
        expect(planted.meaning, isEmpty);
        if (parentContext.hasTextRangeHint) {
          expect(planted.contexts.last.textStartOffset, isNotNull);
        } else {
          expect(planted.contexts.last.textStartOffset, isNull);
          expect(planted.contexts.last.textEndOffset, isNull);
        }
      }
      final reloaded = VocabularyProvider();
      await reloaded.loadData();
      expect(reloaded.allWords.where((word) => word.word == 'planted'), hasLength(1));
      final saved = reloaded.allWords.singleWhere((word) => word.word == 'planted');
      expect(saved.contexts.map((ctx) => ctx.sourceType).toSet(), {'pdf', 'web', 'story'});
      expect(saved.contexts.every((ctx) => ctx.surroundingText == sentence), isTrue);
      reloaded.dispose();
    });

    test('missing source offsets are not invented on the child', () async {
      final parentContext = VocabContext.fromPdf(
        fileName: 'Book.pdf',
        page: 2,
        surroundingText: sentence,
        anchorText: sentence,
      );
      final parent = provider.addWithAutoClassify(
        text: sentence,
        forceType: VocabularyType.sentence,
        forceIndependent: true,
        context: parentContext,
      );
      provider.linkSelectedRelatedWords(
        parentId: parent.id,
        sentence: sentence,
        selected: [spanNamed('planted')],
        parentContext: parentContext,
      );
      await persist();
      final planted = provider.allWords.firstWhere((word) => word.word == 'planted');
      expect(planted.contexts.single.textStartOffset, isNull);
      expect(planted.contexts.single.textEndOffset, isNull);
      expect(planted.contexts.single.surroundingText, sentence);
      expect(planted.contexts.single.sourceName, 'Book.pdf');
      expect(planted.meaning, isEmpty);
    });

    test('a failed Hive write can be retried without a duplicate', () async {
      final parent = provider.addWithAutoClassify(
        text: sentence,
        forceType: VocabularyType.sentence,
        forceIndependent: true,
      );
      await persist();
      await Hive.box<String>('vocabulary_v2').close();
      provider.linkSelectedRelatedWords(
        parentId: parent.id,
        sentence: sentence,
        selected: [spanNamed('flowers')],
      );
      expect(await provider.flushPendingWordSaves(), isFalse);
      await Hive.openBox<String>('vocabulary_v2');
      provider.linkSelectedRelatedWords(
        parentId: parent.id,
        sentence: sentence,
        selected: [spanNamed('flowers')],
      );
      expect(await provider.flushPendingWordSaves(), isTrue);
      expect(
        provider.allWords.where((word) => word.word == 'flowers'),
        hasLength(1),
      );
      final reloaded = VocabularyProvider();
      await reloaded.loadData();
      expect(reloaded.allWords.where((word) => word.word == 'flowers'), hasLength(1));
      expect(reloaded.allWords.where((word) => word.word == sentence), hasLength(1));
      reloaded.dispose();
    });

    test('topic review and context link keep each other', () async {
      final screen =
          File('lib/screens/tools/word_list/word_list_screen.dart').readAsStringSync();
      expect(screen.contains('showReviewTopicPicker'), isTrue);
      expect(screen.contains("case 'review_topics'"), isTrue);
      expect(screen.contains('linkSelectedRelatedWords'), isTrue);
      expect(screen.contains('VocabContextLink.suggest'), isTrue);

      final parent = provider.addWithAutoClassify(
        text: sentence,
        forceType: VocabularyType.sentence,
        forceIndependent: true,
        topic: 'Vuon',
        language: 'vi',
        context: VocabContext.fromStory(
          storyTitle: 'Lesson',
          lineIndex: 1,
          surroundingText: sentence,
          sourceRef: '/tmp/lesson.txt',
          sourceRefType: 'localText',
          anchorText: sentence,
          textStartOffset: 8,
          textEndOffset: 8 + sentence.length,
        ),
      );
      final linked = provider.linkSelectedRelatedWords(
        parentId: parent.id,
        sentence: sentence,
        selected: [spanNamed('planted'), spanNamed('flowers')],
        parentContext: parent.latestContext,
        language: 'vi',
        topic: 'Vuon',
      );
      final other = provider.addWithAutoClassify(
        text: 'train',
        topic: 'Travel',
        language: 'en',
      );
      await persist();

      final before = parent.toJson().toString();
      provider.setReviewTopicScope(ReviewTopicScope.of(['Vuon']));
      expect(provider.filterTopic, isNull);
      expect(parent.toJson().toString(), before);
      expect(parent.childIds, hasLength(2));
      expect(parent.topics, ['Vuon']);
      expect(linked.map((word) => word.meaning), everyElement(isEmpty));

      final queued = buildReviewQueue(
        provider.allWords,
        scope: provider.reviewTopicScope,
      ).map((item) => item.word.word).toSet();
      expect(queued, containsAll([sentence, 'planted', 'flowers']));
      expect(queued, isNot(contains('train')));
      expect(queued, isNot(contains('garden')));

      final garden = memoryTopicFilter(
        provider.allWords,
        provider.reviewTopicScope,
      );
      final born = DateTime.utc(2026);
      expect(
        garden(MemoryItem(
          id: 'vocab_${linked.first.id}',
          word: linked.first.word,
          createdAt: born,
        )),
        isTrue,
      );
      expect(
        garden(MemoryItem(id: 'vocab_${other.id}', word: 'train', createdAt: born)),
        isFalse,
      );

      final restarted = VocabularyProvider();
      await restarted.loadData();
      expect(restarted.reviewTopicScope.isAll, isTrue);
      final savedParent =
          restarted.allWords.singleWhere((word) => word.id == parent.id);
      expect(savedParent.childIds, hasLength(2));
      expect(savedParent.topics, contains('Vuon'));
      expect(savedParent.meaning, isEmpty);
      restarted.dispose();
    });
  });

  group('VOCAB-CONTEXT-LINK-001 save sheet', () {
    Future<VocabularyProvider> openSheet(
      WidgetTester tester, {
      VocabContext Function(String sample)? contextBuilder,
      String text = sentence,
    }) async {
      final provider = VocabularyProvider();
      VocabularyBridge.init(provider);
      await tester.binding.setSurfaceSize(const Size(420, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      addTearDown(provider.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<VocabularyProvider>.value(
          value: provider,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('vi'),
            theme: ThemeData.dark(),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => SelectionSaveSheet.show(
                    context,
                    text: text,
                    sourceLabel: 'Bài mẫu',
                    contextBuilder: contextBuilder,
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byType(SelectionSaveSheetView), findsOneWidget);
      return provider;
    }

    Future<void> save(WidgetTester tester) async {
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      final button = find.byType(FilledButton);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump();
      for (var i = 0; i < 30; i++) {
        if (find.byType(SelectionSaveSheetView).evaluate().isEmpty) return;
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> toggle(WidgetTester tester, String key) async {
      final finder = find.byKey(ValueKey('vocab-related-$key'));
      await tester.ensureVisible(finder);
      final chip = tester.widget<FilterChip>(finder);
      expect(chip.selected, isFalse);
      await tester.tap(finder);
      await tester.pump();
      expect(tester.widget<FilterChip>(finder).selected, isTrue);
    }

    testWidgets('nothing is selected or saved until the user chooses', (tester) async {
      final provider = await openSheet(tester);
      expect(find.byKey(const ValueKey('vocab-related-word-picker')), findsOneWidget);
      expect(find.byKey(const ValueKey('vocab-related-garden')), findsOneWidget);
      expect(tester.widget<FilterChip>(find.byKey(const ValueKey('vocab-related-garden'))).selected, isFalse);
      expect(provider.allWords, isEmpty);
      await tester.tap(find.text('Đóng'));
      await tester.pumpAndSettle();
      expect(provider.allWords, isEmpty);
    });

    testWidgets('none, one, many, existing, topic, language, offsets, restart, retry', (tester) async {
      final withRange = await openSheet(
        tester,
        contextBuilder: (_) => VocabContext.fromStory(
          storyTitle: 'Lesson',
          lineIndex: 3,
          surroundingText: sentence,
          sourceRef: '/tmp/lesson.txt',
          sourceRefType: 'localText',
          anchorText: sentence,
          textStartOffset: 20,
          textEndOffset: 20 + sentence.length,
        ),
      );
      await toggle(tester, 'flowers');
      await toggle(tester, 'planted');
      await tester.ensureVisible(find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'vuon');
      await tester.ensureVisible(find.text('Tiếng Việt'));
      await tester.tap(find.text('Tiếng Việt'));
      await tester.pump();
      await save(tester);
      expect(find.byType(SelectionSaveSheetView), findsNothing);
      expect(await withRange.flushPendingWordSaves(), isTrue);
      final parent = withRange.allWords.singleWhere((word) => word.word == sentence);
      expect(parent.childIds, hasLength(2));
      expect(parent.topics, contains('vuon'));
      expect(parent.languages, contains('vi'));
      final flowers = withRange.allWords.singleWhere((word) => word.word == 'flowers');
      final planted = withRange.allWords.singleWhere((word) => word.word == 'planted');
      expect(flowers.meaning, isEmpty);
      expect(planted.contexts.single.surroundingText, sentence);
      expect(planted.contexts.single.textStartOffset, isNotNull);
      expect(planted.contexts.single.sourceRef, '/tmp/lesson.txt');
      expect(planted.topics, contains('vuon'));
      expect(planted.languages, contains('vi'));
      expect(withRange.allWords.where((word) => word.word.toLowerCase() == 'garden'), isEmpty);

      final reloaded = VocabularyProvider();
      await reloaded.loadData();
      expect(reloaded.allWords.singleWhere((word) => word.id == parent.id).childIds, hasLength(2));
      expect(
        reloaded.allWords.singleWhere((word) => word.id == planted.id).contexts.single.surroundingText,
        sentence,
      );
      reloaded.dispose();
      await Hive.box<String>('vocabulary_v2').clear();

      final existingProvider = VocabularyProvider();
      VocabularyBridge.init(existingProvider);
      final existing = existingProvider.addWithAutoClassify(
        text: 'garden',
        meaning: 'khu vườn cũ',
      );
      existing.understandData.repetitions = 6;
      existingProvider.updateNotes(existing.id, 'giữ ghi chú');
      await existingProvider.flushPendingWordSaves();
      await tester.pumpWidget(
        ChangeNotifierProvider<VocabularyProvider>.value(
          value: existingProvider,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('vi'),
            theme: ThemeData.dark(),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => SelectionSaveSheet.show(
                    context,
                    text: sentence,
                    sourceLabel: 'Bài mẫu',
                    contextBuilder: (_) => VocabContext.fromPdf(
                      fileName: 'Book.pdf',
                      page: 9,
                      surroundingText: sentence,
                      pdfPath: '/tmp/no-such.pdf',
                      anchorText: sentence,
                    ),
                  ),
                  child: const Text('open-existing'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open-existing'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Đã lưu sẵn'), findsWidgets);
      await toggle(tester, 'garden');
      await save(tester);
      expect(existing.meaning, 'khu vườn cũ');
      expect(existing.understandData.repetitions, 6);
      expect(existing.personalNotes, 'giữ ghi chú');
      expect(existing.id, isNotEmpty);
      expect(existing.contexts.any((ctx) => ctx.surroundingText == sentence), isTrue);
      expect(existing.contexts.last.textStartOffset, isNull);
      expect(existing.contexts.last.sourceName, 'Book.pdf');
      final sentenceEntry = existingProvider.allWords.singleWhere((word) => word.word == sentence);
      expect(sentenceEntry.childIds, contains(existing.id));
      expect(existingProvider.allWords.where((word) => word.word.toLowerCase() == 'garden'), hasLength(1));
      existingProvider.dispose();
      await Hive.box<String>('vocabulary_v2').clear();

      final retryProvider = await openSheet(tester);
      await Hive.box<String>('vocabulary_v2').close();
      await save(tester);
      expect(find.byType(SelectionSaveSheetView), findsOneWidget);
      expect(find.text('Chưa lưu được vào WordList'), findsWidgets);
      await Hive.openBox<String>('vocabulary_v2');
      await save(tester);
      expect(find.byType(SelectionSaveSheetView), findsNothing);
      expect(retryProvider.allWords.where((word) => word.word == sentence), hasLength(1));
      final afterRetry = VocabularyProvider();
      await afterRetry.loadData();
      expect(afterRetry.allWords.where((word) => word.word == sentence), hasLength(1));
      afterRetry.dispose();
    });
  });
}
