import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:in4up_core/vocab_level_difficulty.dart';
import 'package:in4up/models/vocab_context.dart';
import 'package:in4up/models/vocabulary_type.dart';
import 'package:in4up/models/word_entry.dart';
import 'package:in4up/providers/vocabulary_bridge.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:in4up/providers/text_provider.dart';
import 'package:in4up/models/word_analysis.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in4up/services/syntax_highlighter_service.dart';
import 'package:in4up/services/vocabulary/vocabulary_form_index.dart';

WordEntry _word(String id, String word, {List<String> forms = const [], String lang = 'en'}) =>
    WordEntry(id: id, word: word, meaning: '', surfaceForms: forms, language: lang);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('confirmed form identity (never stemming)', () {
    test('a guessed inflection never resolves until explicitly confirmed', () {
      final base = _word('base', 'study');
      expect(VocabularyFormIndex([base]).resolve('studied'), isNull);
      base.surfaceForms.add('studied');
      expect(VocabularyFormIndex([base]).resolve(' Studied '), same(base));
      expect(VocabularyFormIndex([base]).resolve('studies'), isNull);
    });
    test('exact form wins, even if it has no rating', () {
      final base = _word('base', 'study', forms: ['studied']);
      base.userDifficulty = DifficultyLevel.easy;
      final exact = _word('exact', 'studied');
      final index = VocabularyFormIndex([base, exact]);
      expect(index.resolve('studied'), same(exact));
      expect(index.resolve('studied')!.userDifficulty, isNull);
    });
    test('ambiguous aliases/senses do not select the first item', () {
      final index = VocabularyFormIndex([
        _word('see', 'see', forms: ['saw']),
        _word('saw-tool', 'saw-tool', forms: ['saw']),
      ]);
      expect(index.resolve('saw'), isNull);
    });
    test('same spelling in two languages requires a language', () {
      final en = _word('en', 'gift', forms: ['gifts']);
      final de = _word('de', 'Gift', lang: 'de');
      final index = VocabularyFormIndex([en, de]);
      expect(index.resolve('gift'), isNull);
      expect(index.resolve('gift', language: 'en-GB'), same(en));
      expect(index.resolve('gift', language: 'de'), same(de));
      expect(index.resolve('gifts', language: 'de'), isNull);
    });
    test('unicode marks and apostrophes are not stripped', () {
      final a = _word('a', 'dhammā', forms: ['dhammānaṃ'], lang: 'pi');
      final index = VocabularyFormIndex([a]);
      expect(index.resolve('dhamma'), isNull);
      expect(index.resolve('dhammānaṃ'), same(a));
    });
  });

  group('additive JSON and copies', () {
    test('new and old flat-score formats round trip', () {
      final base = _word('id', 'give up', forms: ['gave up'])
        ..phraseKind = 'PHRASAL_V'
        ..understand = .25
        ..listen = .5
        ..read = .75;
      for (final flat in [false, true]) {
        final json = jsonDecode(jsonEncode(base.toJson())) as Map<String, dynamic>;
        if (flat) {
          json.remove('understandData');
          json.remove('listenData');
          json.remove('readData');
          json.addAll({'understand': .25, 'listen': .5, 'read': .75});
        }
        final loaded = WordEntry.fromJson(json);
        expect(loaded.id, 'id');
        expect(loaded.surfaceForms, ['gave up']);
        expect(loaded.phraseKind, 'PHRASAL_V');
        expect([loaded.understand, loaded.listen, loaded.read], [.25, .5, .75]);
        final copy = loaded.copyWith(meaning: 'stop trying');
        expect(copy.surfaceForms, ['gave up']);
        expect(copy.phraseKind, 'PHRASAL_V');
        copy.surfaceForms.add('giving up');
        expect(loaded.surfaceForms, ['gave up']);
      }
    });
    test('old entries need no migration; missing keys remain absent', () {
      final json = _word('old', 'word').toJson();
      expect(json.containsKey('surfaceForms'), isFalse);
      expect(json.containsKey('phraseKind'), isFalse);
      expect(WordEntry.fromJson(json).surfaceForms, isEmpty);
    });
  });

  group('provider + reader integration', () {
    late Directory root;
    late VocabularyProvider provider;
    setUpAll(() async {
      root = await Directory.systemTemp.createTemp('vocabulary_forms_');
      Hive.init(root.path);
      await VocabularyProvider.ensureBoxOpen();
      final settings = await Hive.openBox('settings');
      await settings.put('ipa_save_source', 'off');
    });
    tearDownAll(() async {
      await Hive.close();
      await root.delete(recursive: true);
    });
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      provider = VocabularyProvider();
      VocabularyBridge.init(provider);
    });
    tearDown(() async {
      await Hive.box<String>('vocabulary_v2').clear();
      await Hive.box<String>('vocabulary_form_link_ops_v1').clear();
      provider.dispose();
    });
    test('confirming a form keeps the original source and all three histories', () async {
      final base = _word('stable', 'study')
        ..meaning = 'existing definition'
        ..phonetic = '/study/'
        ..understand = .25
        ..listen = .5
        ..read = .75
        ..userDifficulty = DifficultyLevel.medium;
      provider.allWords.add(base);
      final skills = [base.understandData.toJson(), base.listenData.toJson(), base.readData.toJson()];
      final source = VocabContext.fromWeb(url: 'https://example.org/lesson',
          pageTitle: 'Lesson', surroundingText: 'They studied yesterday.', anchorText: 'studied');
      final result = provider.addWithAutoClassify(text: 'studied', canonicalText: 'study',
          meaning: 'replacement', context: source);
      expect(result, same(base));
      expect(result.id, 'stable');
      expect(result.meaning, 'existing definition');
      expect(result.contexts.single.toJson(), source.toJson());
      expect(result.surfaceForms, ['studied']);
      expect([base.understandData.toJson(), base.listenData.toJson(), base.readData.toJson()], skills);
      expect(provider.total, 1);
      expect(VocabularyBridge.difficultyOf('studied'), DifficultyLevel.medium);
      expect(VocabularyBridge.exportDifficultyMap()['studied'], 'medium');
      expect(VocabularyBridge.exportRecallMetadata()['studied']?['canonical'], 'study');
      await Hive.box<String>('vocabulary_v2').flush();
      final reloaded = WordEntry.fromJson(jsonDecode(Hive.box<String>('vocabulary_v2').get(base.id)!));
      expect(reloaded.surfaceForms, ['studied']);
      expect(reloaded.contexts.single.anchorText, 'studied');
    });
    test('quick saving a confirmed spelling does not copy its IPA to the lemma', () {
      final base = _word('stable', 'work', forms: ['worked']);
      provider.allWords.add(base);
      final result = provider.addWithAutoClassify(text: 'worked', phonetic: '/worked/', meaning: 'surface meaning');
      expect(result, same(base));
      expect(result.phonetic, isNull);
      expect(result.meaning, isEmpty);
      expect(provider.total, 1);
    });
    test('legacy Read/PDF double-save cannot manufacture a duplicate alias entry', () {
      final base = _word('stable', 'work', forms: ['worked']);
      provider.allWords.add(base);
      provider.addWithAutoClassify(text: 'worked');
      VocabularyBridge.addFromAnalyzed(word: 'worked', meaning: 'surface', phonetic: '/surface/');
      expect(provider.total, 1);
      expect(provider.findByWord('worked'), isNull);
      expect(provider.resolveSurfaceForm('worked'), same(base));
    });
    test('the reader shares difficulty, not the lemma IPA or definition/CEFR', () {
      final base = _word('stable', 'study', forms: ['studied'])
        ..meaning = 'user lemma definition'
        ..phonetic = '/lemma/'
        ..userDifficulty = DifficultyLevel.hard;
      provider.allWords.add(base);
      final word = SyntaxHighlighterService.instance.analyzeWord('studied');
      expect(word.userDifficulty, DifficultyLevel.hard);
      expect(word.isSaved, isTrue);
      expect(word.phonetic, isNot('/lemma/'));
      expect(word.meaning, isNot('user lemma definition'));
      // Unlink invalidates the overlay even for an already cached line.
      SyntaxHighlighterService.analyzeLine('studied');
      provider.unlinkSurfaceForm(base.id, 'studied');
      expect(SyntaxHighlighterService.analyzeLine('studied').single.userDifficulty, isNull);
      expect(VocabularyBridge.exportDifficultyMap().containsKey('studied'), isFalse);
      expect(provider.total, 1);
    });
    test('keep separate and old exact entries override inherited difficulty', () {
      final base = _word('stable', 'study', forms: ['studied'])..userDifficulty = DifficultyLevel.easy;
      provider.allWords.add(base);
      final variant = provider.addWithAutoClassify(text: 'studied', canonicalText: 'studied');
      expect(provider.total, 2);
      expect(variant.id, isNot(base.id));
      expect(VocabularyBridge.difficultyOf('studied'), isNull);
      expect(base.surfaceForms, ['studied']);
      expect(VocabularyBridge.exportDifficultyMap().containsKey('studied'), isFalse);
    });
    test('canonical entry is scoped to language, not the first same-spelling entry', () {
      final de = _word('de', 'gift', lang: 'de');
      provider.allWords.add(de);
      final en = provider.addWithAutoClassify(text: 'gifts', canonicalText: 'gift', language: 'en');
      expect(en.id, isNot(de.id));
      expect(en.surfaceForms, ['gifts']);
      expect(de.surfaceForms, isEmpty);
    });
    test('an already open Read document refreshes on rating and unlink (late bridge too)', () async {
      VocabularyBridge.detach(provider);
      final reader = TextProvider();
      reader.setAnalyzedLines([
        [const AnalyzedWord(word: 'studied'), const AnalyzedWord(word: 'study')],
      ]);
      final base = _word('stable', 'study', forms: ['studied']);
      provider.allWords.add(base);
      VocabularyBridge.init(provider);
      provider.updateDifficulty(base.id, DifficultyLevel.hard);
      expect(reader.analyzedLines.first.map((word) => word.userDifficulty),
          [DifficultyLevel.hard, DifficultyLevel.hard]);
      provider.unlinkSurfaceForm(base.id, 'studied');
      expect(reader.analyzedLines.first.first.userDifficulty, isNull);
      expect(reader.analyzedLines.first.first.isSaved, isFalse);
      expect(reader.analyzedLines.first.last.userDifficulty, DifficultyLevel.hard);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      reader.dispose();
    });
    test('a disposed bridge never exposes a dead provider', () {
      final temporary = VocabularyProvider();
      VocabularyBridge.init(temporary);
      temporary.dispose();
      expect(VocabularyBridge.isReady, isFalse);
      expect(VocabularyBridge.notifier, isNull);
      VocabularyBridge.init(provider);
    });
    test('changing lexical container preserves grammar subtype and existing reviews', () {
      final phrase = provider.addWithAutoClassify(
        text: 'in the morning', forceType: VocabularyType.phrase,
      );
      phrase.understand = .4;
      expect(phrase.phraseKind, 'PP');
      provider.updateWord(phrase.id, vocabType: VocabularyType.sentence);
      expect(phrase.vocabType, VocabularyType.sentence);
      expect(phrase.phraseKind, 'PP');
      expect(phrase.understand, .4);
      final explicitlyUpdated = provider.addWithAutoClassify(
        text: 'in the morning',
        forceType: VocabularyType.word,
        applyTypeToExisting: true,
      );
      expect(explicitlyUpdated, same(phrase));
      expect(phrase.vocabType, VocabularyType.word);
      expect(phrase.phraseKind, 'PP');
      expect(phrase.understand, .4);
    });
    test('selected phrase keeps independent review identity from linked words', () {
      final component = _word('component', 'ice', forms: ['break the ice']);
      provider.allWords.add(component);
      final phrase = provider.addWithAutoClassify(
        text: 'break the ice',
        forceType: VocabularyType.phrase,
        forceIndependent: true,
      );
      expect(phrase.id, isNot(component.id));
      expect(phrase.word, 'break the ice');
      expect(phrase.vocabType, VocabularyType.phrase);
      provider.reviewWordSkill(phrase.id, Skill.read, 5);
      expect(phrase.readData.totalReviews, 1);
      expect(component.readData.totalReviews, 0);
      expect(provider.allWords, contains(phrase));
    });
    test('PDF source spans round-trip independently and retain UTF-16/y-up anchors', () {
      const source = 'x 🧠 gap e\u0301 🧠';
      final firstStart = source.indexOf('🧠');
      final secondStart = source.lastIndexOf('🧠');
      final firstEnd = firstStart + '🧠'.length;
      final secondEnd = secondStart + '🧠'.length;
      final spans = [
        VocabSourceSpan(
          pageIndexHint: 2,
          startOffset: firstStart,
          endOffset: firstEnd,
          anchorText: '🧠',
          rectHint: const Rect.fromLTRB(10, 30, 50, 12),
        ),
        VocabSourceSpan(
          pageIndexHint: 2,
          startOffset: secondStart,
          endOffset: secondEnd,
          anchorText: '🧠',
          rectHint: const Rect.fromLTRB(60, 30, 100, 12),
        ),
      ];
      expect(source.substring(firstStart, firstEnd), '🧠');
      expect(firstEnd - firstStart, 2); // a surrogate pair uses two UTF-16 units
      expect(source.substring(secondStart, secondEnd), '🧠');
      expect('e\u0301'.length, 2); // combining mark is not a grapheme offset
      final context = VocabContext.fromPdf(
        fileName: 'reader.pdf',
        page: 3,
        pageIndexHint: 2,
        pdfPath: '/docs/reader.pdf',
        surroundingText: '🧠 🧠',
        anchorText: '🧠 🧠',
        textStartOffset: firstStart,
        textEndOffset: firstEnd,
        sourceSpans: spans,
      );
      final restored = VocabContext.fromJson(
        jsonDecode(jsonEncode(context.toJson())) as Map<String, dynamic>,
      );
      expect(restored.sourceRef, '/docs/reader.pdf');
      expect(restored.pageIndexHint, 2);
      expect(restored.sourceSpans, hasLength(2));
      expect(restored.sourceSpans[0].startOffset, firstStart);
      expect(restored.sourceSpans[1].startOffset, secondStart);
      expect(restored.sourceSpans[0].rectHint!.top, 30);
      expect(restored.sourceSpans[0].rectHint!.bottom, 12);
      expect(context.isLikelyDuplicateOf(restored), isTrue);
      final differentOccurrence = context.copyWith(sourceSpans: [
        const VocabSourceSpan(pageIndexHint: 2, startOffset: 99, endOffset: 105),
      ]);
      expect(context.isLikelyDuplicateOf(differentOccurrence), isFalse);
    });
  });
}
