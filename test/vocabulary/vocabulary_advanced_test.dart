import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:in4up/models/word_entry.dart';
import 'package:in4up/knowledge/migration/word_entry_migrator.dart';
import 'package:in4up/models/vocab_context.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:in4up/services/vocabulary/vocabulary_form_index.dart';
import 'package:in4up/services/vocabulary/vocabulary_reconciliation.dart';
import 'package:in4up/services/vocabulary/local_expression_lexicon.dart';

WordEntry word(String id, String text, {String language = 'en', String? pos, String? sense}) =>
    WordEntry(id: id, word: text, meaning: 'meaning of $id', language: language,
        partOfSpeech: pos, senseLabel: sense);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('additive sense identity', () {
    test('old JSON unchanged, legacy and current scores retain new fields', () {
      final old = word('old', 'bank').toJson();
      for (final key in ['senseLabel', 'partOfSpeech', 'expressionId']) {
        expect(old.containsKey(key), isFalse);
      }
      final entry = word('river', 'bank', pos: 'noun', sense: 'river edge')
        ..expressionId = 'future.lexicon.unknown'
        ..understand = .2 ..listen = .4 ..read = .6;
      for (final flat in [false, true]) {
        final json = jsonDecode(jsonEncode(entry.toJson())) as Map<String, dynamic>;
        if (flat) {
          for (final key in ['understandData', 'listenData', 'readData']) { json.remove(key); }
          json.addAll({'understand': .2, 'listen': .4, 'read': .6});
        }
        final loaded = WordEntry.fromJson(json).copyWith(meaning: 'edge');
        expect(loaded.partOfSpeech, 'noun');
        expect(loaded.senseLabel, 'river edge');
        expect(loaded.expressionId, 'future.lexicon.unknown');
        expect([loaded.understand, loaded.listen, loaded.read], [.2, .4, .6]);
      }
    });
    test('unscoped homographs stay ambiguous; a supplied sense/POS can resolve', () {
      final noun = word('noun', 'saw', pos: 'noun', sense: 'tool');
      final verb = word('verb', 'saw', pos: 'verb', sense: 'cut');
      final see = word('see', 'see')..surfaceForms.add('saw');
      final index = VocabularyFormIndex([noun, verb, see]);
      expect(index.resolve('saw'), isNull);
      expect(index.resolve('saw', partOfSpeech: 'NOUN'), same(noun));
      expect(index.resolve('saw', senseLabel: 'CUT'), same(verb));
      expect(index.resolve('saw', senseLabel: 'vision'), isNull);
      expect(index.resolve('saw', partOfSpeech: 'adjective'), isNull);
    });
  });

  test('Knowledge migration reports lexical fields not represented in schema v1', () {
    final entry = word('migrate', 'bank', pos: 'noun', sense: 'river')
      ..expressionId = 'unknown';
    final result = WordEntryMigrator.migrate([entry]);
    expect(result.report.fieldsNotRepresentedInV1,
      containsAll(['partOfSpeech', 'senseLabel', 'expressionId']));
    expect(entry.senseLabel, 'river');
  });

  group('offline preview', () {
    test('unique inflection with existing base only; no mutation', () {
      final words = [word('study', 'study'), word('studied', 'studied')];
      final before = jsonEncode(words.map((w) => w.toJson()).toList());
      final plan = VocabularyReconciliation.preview(words);
      expect(plan.single.sourceId, 'studied');
      expect(plan.single.targetId, 'study');
      expect(jsonEncode(words.map((w) => w.toJson()).toList()), before);
      expect(VocabularyReconciliation.preview(words, limit: 0), isEmpty);
      expect(() => plan.clear(), throwsUnsupportedError);
    });
    test('ambiguous, derived, cross-language and missing lemmas stay out', () {
      final words = [word('saw', 'saw'), word('see', 'see'),
        word('good', 'good'), word('better', 'better'),
        word('happy', 'happy'), word('happily', 'happily'),
        word('work', 'work'), word('worked', 'worked', language: 'de'),
        word('ran', 'ran')];
      expect(VocabularyReconciliation.preview(words), isEmpty);
    });
    test('conflicting sense/POS and multiple alias owners are excluded', () {
      final base = word('base', 'study', pos: 'noun', sense: 'room');
      final form = word('form', 'studied', pos: 'verb', sense: 'learn');
      expect(VocabularyReconciliation.preview([base, form]), isEmpty);
      base.partOfSpeech = form.partOfSpeech = null;
      base.senseLabel = form.senseLabel = null;
      final other = word('other', 'learn')..surfaceForms.add('studied');
      expect(VocabularyReconciliation.preview([base, form, other]), isEmpty);
    });
    test('homograph target can be scoped, otherwise is never picked arbitrarily', () {
      final words = [word('learn', 'study', sense: 'learn'),
        word('room', 'study', sense: 'room'), word('surface', 'studied')];
      expect(VocabularyReconciliation.preview(words), isEmpty);
      words.last.senseLabel = 'learn';
      expect(VocabularyReconciliation.preview(words).single.targetId, 'learn');
    });
    test('proposal becomes stale when meaning or language changes', () {
      final base = word('base', 'study');
      final form = word('form', 'studied');
      final proposal = VocabularyReconciliation.preview([base, form]).single;
      expect(VocabularyReconciliation.isCurrent(proposal, [base, form]), isTrue);
      base.meaning = 'another sense';
      expect(VocabularyReconciliation.isCurrent(proposal, [base, form]), isFalse);
    });
  });

  group('curated expression readings', () {
    test('case, whitespace, original UTF-16 offsets and repeated spans', () {
      const text = '😀 A PIECE  of cake; a piece of cake.';
      final found = LocalExpressionLexicon.detect(text);
      expect(found.length, 2);
      expect(found.first.start, 3);
      expect(found.first.surface, 'A PIECE  of cake');
      for (final match in found) {
        expect(text.substring(match.start, match.end), match.surface);
        expect(match.entry.provenance, 'In4Up editorial lexicon v1');
      }
    });
    test('never bridges punctuation, affixes, hyphens, Unicode words or negation', () {
      for (final text in ['break, the ice', 'unbreak the ice', 'break the ice-cold',
        'break_the_ice', 'ébreak the ice', 'break the iceé', 'break not the ice']) {
        expect(LocalExpressionLexicon.detect(text), isEmpty, reason: text);
      }
    });
    test('literal readings remain suggestions; no fuzzy inflection or network', () {
      expect(LocalExpressionLexicon.detect('a piece of cake').single.entry.kind, 'idiom');
      expect(LocalExpressionLexicon.detect('broke the ice'), isEmpty);
      expect(LocalExpressionLexicon.detect('heavy rain', language: 'de'), isEmpty);
      expect(LocalExpressionLexicon.detect('heavy rain', language: 'en-GB'), hasLength(1));
      expect(LocalExpressionLexicon.detect('a' * 10001), isEmpty);
      expect(LocalExpressionLexicon.byId('unknown'), isNull);
      expect(LocalExpressionLexicon.entries.map((e) => e.id).toSet().length,
          LocalExpressionLexicon.entries.length);
    });
  });

  group('persisted confirmation and undo', () {
    late Directory root;
    late VocabularyProvider provider;
    setUpAll(() async {
      root = await Directory.systemTemp.createTemp('vocab-advanced-');
      Hive.init(root.path);
      await Hive.openBox<String>('vocabulary_v2');
      await Hive.openBox('settings');
    });
    tearDownAll(() async { await Hive.close(); await root.delete(recursive: true); });
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      provider = VocabularyProvider();
    });
    tearDown(() async {
      provider.dispose();
      await Hive.box<String>('vocabulary_v2').clear();
      if (Hive.isBoxOpen('vocabulary_form_link_ops_v1')) {
        await Hive.box<String>('vocabulary_form_link_ops_v1').clear();
      }
    });
    test('confirm + reload + undo keeps IDs, evidence and all skill histories', () async {
      final base = word('base', 'study')..surfaceForms.add('studies');
      final form = word('form', 'studied')
        ..understand = .2 ..listen = .4 ..read = .6
        ..contexts.add(VocabContext.fromWeb(url: 'https://example.org/lesson',
          pageTitle: 'Lesson', surroundingText: 'We studied.', anchorText: 'studied'));
      provider.allWords.addAll([base, form]);
      final sourceJson = jsonEncode(form.toJson());
      final plan = VocabularyReconciliation.preview(provider.allWords);
      final receipt = await provider.confirmFormLinks([...plan, ...plan]);
      expect(receipt.count, 1);
      expect(base.surfaceForms, ['studies', 'studied']);
      expect(provider.resolveSurfaceForm('studied'), same(form));
      expect(jsonEncode(form.toJson()), sourceJson);
      final stored = WordEntry.fromJson(jsonDecode(Hive.box<String>('vocabulary_v2').get('base')!));
      expect(stored.surfaceForms, ['studies', 'studied']);
      expect(await provider.undoFormLinks(receipt), 1);
      expect(base.surfaceForms, ['studies']);
      expect(await provider.undoFormLinks(receipt), 0);
      expect(jsonEncode(form.toJson()), sourceJson);
    });
    test('stale preview and stale undo never overwrite subsequent lexical edits', () async {
      final base = word('base', 'study');
      final form = word('form', 'studied');
      provider.allWords.addAll([base, form]);
      var plan = VocabularyReconciliation.preview(provider.allWords);
      form.meaning = 'changed while reviewing';
      expect((await provider.confirmFormLinks(plan)).count, 0);
      plan = VocabularyReconciliation.preview(provider.allWords);
      final receipt = await provider.confirmFormLinks(plan);
      base.senseLabel = 'new manual edit';
      expect(await provider.undoFormLinks(receipt), 0);
      expect(base.surfaceForms, ['studied']);
    });
    test('batch can add two forms to one target; review changes do not block undo', () async {
      final base = word('base', 'study');
      provider.allWords.addAll([base, word('a', 'studied'), word('b', 'studies')]);
      final receipt = await provider.confirmFormLinks(
          VocabularyReconciliation.preview(provider.allWords));
      expect(receipt.count, 2);
      base.understand = .8;
      expect(await provider.undoFormLinks(receipt), 2);
      expect(base.understand, .8);
    });
    test('one batch cannot create two alias owners for the same spelling', () async {
      provider.allWords.addAll([
        word('base-a', 'study', sense: 'learn'),
        word('base-b', 'study', sense: 'room'),
        word('form-a', 'studied', sense: 'learn'),
        word('form-b', 'studied', sense: 'room'),
      ]);
      final plan = VocabularyReconciliation.preview(provider.allWords);
      expect(plan, hasLength(2));
      final receipt = await provider.confirmFormLinks(plan);
      expect(receipt.count, 1);
      expect(provider.allWords.where((w) => w.surfaceForms.contains('studied')), hasLength(1));
    });
    test('separate sense has fresh reviews; original evidence/identity unchanged', () async {
      final original = word('original', 'bank', pos: 'noun', sense: 'finance')
        ..understand = .9 ..listen = .5 ..read = .7
        ..surfaceForms.add('banks');
      provider.allWords.add(original);
      final before = jsonEncode(original.toJson());
      final created = await provider.createSeparateSense(original.id,
        senseLabel: 'river edge', meaning: 'land beside a river', partOfSpeech: 'noun');
      expect(created.id, isNot(original.id));
      expect(created.word, 'bank');
      expect(created.senseLabel, 'river edge');
      expect([created.understand, created.listen, created.read], [0, 0, 0]);
      expect(created.contexts, isEmpty);
      expect(created.surfaceForms, isEmpty);
      expect(jsonEncode(original.toJson()), before);
      expect(provider.resolveSurfaceForm('bank'), isNull);
      expect(provider.formIndex.resolve('bank', senseLabel: 'river edge'), same(created));
      expect(Hive.box<String>('vocabulary_v2').containsKey(created.id), isTrue);
      await expectLater(provider.createSeparateSense(original.id,
        senseLabel: 'RIVER EDGE', meaning: 'duplicate'), throwsArgumentError);
      await expectLater(provider.createSeparateSense(original.id,
        senseLabel: '', meaning: 'missing'), throwsArgumentError);
    });
    test('undo receipt survives provider restart and duplicate undo is a no-op', () async {
      final base = word('base', 'study')..understand = .3;
      final form = word('form', 'studied');
      provider.allWords.addAll([base, form]);
      final receipt = await provider.confirmFormLinks(
        VocabularyReconciliation.preview(provider.allWords),
      );
      expect(receipt.count, 1);
      await Hive.box<String>('vocabulary_v2').flush();

      final restarted = VocabularyProvider();
      await restarted.loadData();
      final durableReceipt = restarted.latestUndoableFormLinkReceipt;
      expect(durableReceipt, isNotNull);
      expect(durableReceipt!.operationId, receipt.operationId);
      final restartedBase = restarted.findById('base')!;
      expect(restartedBase.surfaceForms, ['studied']);
      restarted.reviewWordSkill('base', Skill.read, 5);
      expect(await restarted.undoFormLinks(durableReceipt), 1);
      expect(await restarted.undoFormLinks(durableReceipt), 0);
      expect(restartedBase.surfaceForms, isEmpty);
      expect(restartedBase.understand, .3);
      expect(restartedBase.readData.totalReviews, 1);
      restarted.dispose();
    });
    test('startup resumes an entry write that landed before journal acknowledgement', () async {
      final target = word('target', 'study');
      final before = FormLinkProposal.stamp(target);
      target.surfaceForms.add('studied');
      final after = FormLinkProposal.stamp(target);
      provider.allWords.add(target);
      await Hive.box<String>('vocabulary_v2').put(target.id, jsonEncode(target.toJson()));
      final operation = FormLinkOperation(
        id: 'crash-apply',
        createdAt: DateTime.now(),
        state: 'applying',
        targets: [FormLinkOperationItem(
          targetId: target.id,
          forms: const ['studied'],
          beforeStamp: before,
          afterStamp: after,
        )],
      );
      if (!Hive.isBoxOpen('vocabulary_form_link_ops_v1')) {
        await Hive.openBox<String>('vocabulary_form_link_ops_v1');
      }
      await Hive.box<String>('vocabulary_form_link_ops_v1').put(
        operation.id, jsonEncode(operation.toJson()),
      );

      final restarted = VocabularyProvider();
      await restarted.loadData();
      final recovered = restarted.findById('target')!;
      expect(recovered.surfaceForms, ['studied']);
      expect(restarted.latestUndoableFormLinkReceipt?.operationId, 'crash-apply');
      final replayed = await restarted.replayFormLinkOperation('crash-apply');
      expect(replayed?.count, 1);
      expect(recovered.surfaceForms, ['studied']);
      restarted.dispose();
    });
    test('startup resumes interrupted undo after alias persistence', () async {
      final target = word('target', 'study');
      final before = FormLinkProposal.stamp(target);
      target.surfaceForms.add('studied');
      final after = FormLinkProposal.stamp(target);
      target.surfaceForms.clear(); // Disk has the undo-side state already.
      provider.allWords.add(target);
      await Hive.box<String>('vocabulary_v2').put(target.id, jsonEncode(target.toJson()));
      final operation = FormLinkOperation(
        id: 'crash-undo',
        createdAt: DateTime.now(),
        state: 'undoing',
        targets: [FormLinkOperationItem(
          targetId: target.id,
          forms: const ['studied'],
          beforeStamp: before,
          afterStamp: after,
          state: 'applied',
        )],
      );
      if (!Hive.isBoxOpen('vocabulary_form_link_ops_v1')) {
        await Hive.openBox<String>('vocabulary_form_link_ops_v1');
      }
      await Hive.box<String>('vocabulary_form_link_ops_v1').put(
        operation.id, jsonEncode(operation.toJson()),
      );

      final restarted = VocabularyProvider();
      await restarted.loadData();
      expect(restarted.findById('target')!.surfaceForms, isEmpty);
      expect(restarted.latestUndoableFormLinkReceipt, isNull);
      expect(await restarted.undoFormLinks(FormLinkReceipt(
        operationId: 'crash-undo', added: const {'target': ['studied']},
        afterStamps: const {},
      )), 0);
      restarted.dispose();
    });
    test('undo I/O failure remains recoverable after storage reopens', () async {
      final base = word('base', 'study');
      final form = word('form', 'studied');
      provider.allWords.addAll([base, form]);
      final receipt = await provider.confirmFormLinks(
        VocabularyReconciliation.preview(provider.allWords),
      );
      await Hive.box<String>('vocabulary_v2').flush();
      await Hive.box<String>('vocabulary_v2').close();
      await expectLater(provider.undoFormLinks(receipt), throwsA(anything));
      expect(base.surfaceForms, ['studied']);
      await Hive.openBox<String>('vocabulary_v2');
      final restarted = VocabularyProvider();
      await restarted.loadData();
      expect(restarted.findById('base')!.surfaceForms, isEmpty);
      expect(restarted.latestUndoableFormLinkReceipt, isNull);
      restarted.dispose();
    });
    test('restart detects lexical conflict without overwriting it during undo', () async {
      final base = word('base', 'study');
      final form = word('form', 'studied');
      provider.allWords.addAll([base, form]);
      await provider.confirmFormLinks(
        VocabularyReconciliation.preview(provider.allWords),
      );
      base.meaning = 'new synced meaning';
      await Hive.box<String>('vocabulary_v2').put(base.id, jsonEncode(base.toJson()));
      final restarted = VocabularyProvider();
      await restarted.loadData();
      final receipt = restarted.latestUndoableFormLinkReceipt!;
      expect(await restarted.undoFormLinks(receipt), 0);
      final unchanged = restarted.findById('base')!;
      expect(unchanged.meaning, 'new synced meaning');
      expect(unchanged.surfaceForms, ['studied']);
      restarted.dispose();
    });
    test('closed storage surfaces failure and rolls back alias mutation', () async {
      final base = word('base', 'study');
      provider.allWords.addAll([base, word('form', 'studied')]);
      final plan = VocabularyReconciliation.preview(provider.allWords);
      await Hive.box<String>('vocabulary_v2').putAll({
        for (final entry in provider.allWords)
          entry.id: jsonEncode(entry.toJson()),
      });
      await Hive.box<String>('vocabulary_v2').close();
      await expectLater(provider.confirmFormLinks(plan), throwsA(anything));
      expect(base.surfaceForms, isEmpty);
      await Hive.openBox<String>('vocabulary_v2');
      final recovered = VocabularyProvider();
      await recovered.loadData();
      expect(recovered.findById('base')!.surfaceForms, ['studied']);
      expect(recovered.latestUndoableFormLinkReceipt, isNotNull);
      recovered.dispose();
    });
  });
}
