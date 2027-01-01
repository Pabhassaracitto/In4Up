// VOCAB-TOPIC-MANAGE-001 (THƯ-54) — xoá và gộp chủ đề Wordlist an toàn.
//
// Bằng chứng qua ba tầng, dữ liệu giả độc lập (Hive tmp, không đụng
// Dropbox/user data):
//  1. Service thuần `planTopicChange` — so khớp chính xác từng ký tự, giữ
//     thứ tự nhãn, không đụng nghĩa/ảnh/ngữ cảnh/SRS.
//  2. Provider + Hive thật — ghi qua journal `vocab_topic_ops_v1`:
//     pending → applied, undo bền vững, phục hồi fail-closed khi restart
//     gặp `pending`/`failed`, tuần tự hoá thao tác đồng thời, stale khi
//     dữ liệu phân nhánh khỏi before.
//  3. Widget `showTopicManageSheet` — danh sách + số từ → chọn thao tác →
//     xem trước → xác nhận; Hủy ở mọi bước không ghi gì.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/l10n/app_localizations.dart';
import 'package:in4up/models/review_topic_scope.dart';
import 'package:in4up/models/word_entry.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:in4up/screens/tools/word_list/topic_manage_sheet.dart';
import 'package:in4up/services/vocabulary/vocab_topic_manager.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

WordEntry _word(
  String id,
  List<String> topics, {
  String? text,
  String language = 'en',
}) =>
    WordEntry(
      id: id,
      word: text ?? 'word-$id',
      meaning: 'meaning-$id',
      language: language,
      topics: topics,
      understandData:
          SkillReviewData(nextReview: DateTime(2027, 1, 1)),
      listenData: SkillReviewData(nextReview: DateTime(2027, 2, 1)),
    );

class _SheetFakeProvider extends VocabularyProvider {
  final List<String> deleteCalls = <String>[];
  final List<String> mergeTargets = <String>[];
  TopicMutationFailure? nextFailure;
  bool nextRolledBack = true;

  @override
  TopicChangePlan previewTopicChange({
    required TopicOperationKind kind,
    required String source,
    String? target,
  }) =>
      planTopicChange(
        words: allWords,
        customTopics: const <String>{},
        kind: kind,
        source: source,
        target: target,
      );

  @override
  Future<TopicMutationResult> deleteTopic(String source) async {
    deleteCalls.add(source);
    if (nextFailure == TopicMutationFailure.stale) {
      return const TopicMutationResult.stale();
    }
    if (nextFailure == TopicMutationFailure.write) {
      return TopicMutationResult.writeFailed(rolledBack: nextRolledBack);
    }
    final plan = previewTopicChange(
        kind: TopicOperationKind.delete, source: source);
    for (final change in plan.changes) {
      allWords.firstWhere((w) => w.id == change.wordId).topics =
          List.of(change.after);
    }
    return TopicMutationResult.success(TopicOperationJournal(
      id: 'fake-delete',
      plan: plan,
      status: TopicOperationJournal.statusApplied,
      createdAt: DateTime.now(),
    ));
  }

  @override
  Future<TopicMutationResult> mergeTopic(String source, String target) async {
    mergeTargets.add(target);
    if (nextFailure == TopicMutationFailure.stale) {
      return const TopicMutationResult.stale();
    }
    if (nextFailure == TopicMutationFailure.write) {
      return TopicMutationResult.writeFailed(rolledBack: nextRolledBack);
    }
    final plan = previewTopicChange(
        kind: TopicOperationKind.merge, source: source, target: target);
    for (final change in plan.changes) {
      allWords.firstWhere((w) => w.id == change.wordId).topics =
          List.of(change.after);
    }
    return TopicMutationResult.success(TopicOperationJournal(
      id: 'fake-merge',
      plan: plan,
      status: TopicOperationJournal.statusApplied,
      createdAt: DateTime.now(),
    ));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('VOCAB-TOPIC-MANAGE-001: service thuần (không Hive)', () {
    test('xoá nhãn khỏi từ đơn chủ đề và đa chủ đề, giữ thứ tự', () {
      final words = [
        _word('a', ['Food']),
        _word('b', ['Food', 'Travel']),
        _word('c', ['Travel']),
        _word('d', []),
      ];
      final plan = planTopicChange(
        words: words,
        customTopics: {},
        kind: TopicOperationKind.delete,
        source: 'Food',
      );
      expect(plan.kind, TopicOperationKind.delete);
      expect(plan.source, 'Food');
      expect(plan.target, isNull);
      expect(plan.targetIsNew, isFalse);
      expect(plan.affectedWordCount, 2);
      expect(plan.changes.map((c) => c.wordId), ['a', 'b']);
      expect(plan.changes[0].before, ['Food']);
      expect(plan.changes[0].after, isEmpty);
      expect(plan.changes[1].before, ['Food', 'Travel']);
      expect(plan.changes[1].after, ['Travel']);
      // Dữ liệu gốc KHÔNG bị đụng: plan chỉ đọc.
      expect(words[0].topics, ['Food']);
      expect(words[1].topics, ['Food', 'Travel']);
      expect(words[0].word, 'word-a');
      // Nghĩa/ảnh/ngữ cảnh/SRS không nằm trong diff.
      expect(words[0].meaning, 'meaning-a');
      expect(words[0].understandData!.nextReview, DateTime(2027, 1, 1));
    });

    test('gộp sang đích mới: thay tại vị trí nguồn, đích vào customTopics',
        () {
      final words = [
        _word('a', ['Fruit']),
        _word('b', ['Travel', 'Fruit']),
        _word('c', ['Fruit', 'Food']),
      ];
      final plan = planTopicChange(
        words: words,
        customTopics: {'Fruit'},
        kind: TopicOperationKind.merge,
        source: 'Fruit',
        target: 'Trái cây',
      );
      expect(plan.targetIsNew, isTrue);
      expect(plan.impact.customTopicsAfter, {'Trái cây'});
      expect(plan.changes[0].after, ['Trái cây']);
      // Nhãn đích đứng TẠI VỊ TRÍ của nhãn nguồn, không đè nhãn khác.
      expect(plan.changes[1].after, ['Travel', 'Trái cây']);
      expect(plan.changes[2].after, ['Trái cây', 'Food']);
    });

    test('gộp sang đích có sẵn: khử trùng, không tạo nhãn lặp', () {
      final words = [
        _word('a', ['Fruit']),
        _word('b', ['Food', 'Fruit']),
        _word('c', ['Fruit', 'Food']),
      ];
      final plan = planTopicChange(
        words: words,
        customTopics: {'Fruit', 'Food'},
        kind: TopicOperationKind.merge,
        source: 'Fruit',
        target: 'Food',
      );
      expect(plan.targetIsNew, isFalse);
      expect(plan.impact.customTopicsAfter, {'Food'});
      expect(plan.changes[0].after, ['Food']);
      expect(plan.changes[1].after, ['Food']);
      expect(plan.changes[2].after, ['Food']);
    });

    test('so khớp chính xác từng ký tự: Fruit và fruit là hai chủ đề', () {
      final words = [
        _word('lo', ['fruit']),
        _word('up', ['Fruit']),
      ];
      // Gộp Fruit → FRUIT: đích mới (không khớp chính xác với 'fruit').
      final plan = planTopicChange(
        words: words,
        customTopics: {},
        kind: TopicOperationKind.merge,
        source: 'Fruit',
        target: 'FRUIT',
      );
      expect(plan.affectedWordCount, 1);
      expect(plan.changes.single.wordId, 'up');
      expect(plan.changes.single.after, ['FRUIT']);
      // Từ 'fruit' (thường) không bị kéo vào.
      expect(words[0].topics, ['fruit']);
    });

    test('nhãn rỗng bị bỏ qua, không phá danh sách', () {
      final words = [_word('a', ['Food', ''])];
      final plan = planTopicChange(
        words: words,
        customTopics: {},
        kind: TopicOperationKind.delete,
        source: 'Food',
      );
      expect(plan.changes.single.after, isEmpty);
    });

    test('chủ đề custom không có từ: xoá chỉ bỏ tên khỏi metadata', () {
      final plan = planTopicChange(
        words: [_word('a', ['Food'])],
        customTopics: {'Đã học', 'Food'},
        kind: TopicOperationKind.delete,
        source: 'Đã học',
      );
      expect(plan.changes, isEmpty);
      expect(plan.affectedWordCount, 0);
      expect(plan.impact.customTopicsAfter, {'Food'});
    });

    test('đầu vào không hợp lệ ném đúng lỗi', () {
      final words = [_word('a', ['Food'])];
      List<Object?> errors(Function() run) {
        try {
          run();
        } on TopicPlanException catch (e) {
          return [e.failure];
        }
        return [];
      }

      expect(
          errors(() => planTopicChange(
              words: words,
              customTopics: {},
              kind: TopicOperationKind.delete,
              source: '')),
          [TopicPlanFailure.emptySource]);
      expect(
          errors(() => planTopicChange(
              words: words,
              customTopics: {},
              kind: TopicOperationKind.delete,
              source: 'Missing')),
          [TopicPlanFailure.sourceMissing]);
      expect(
          errors(() => planTopicChange(
              words: words,
              customTopics: {},
              kind: TopicOperationKind.merge,
              source: 'Food',
              target: '')),
          [TopicPlanFailure.emptyTarget]);
      expect(
          errors(() => planTopicChange(
              words: words,
              customTopics: {},
              kind: TopicOperationKind.merge,
              source: 'Food',
              target: 'Food')),
          [TopicPlanFailure.sameName]);
    });

    test('impact bộ lọc WordList: xoá bỏ lọc, gộp theo đích', () {
      final words = [_word('a', ['Food'])];
      final deleted = planTopicChange(
        words: words,
        customTopics: {'Food'},
        kind: TopicOperationKind.delete,
        source: 'Food',
        filterTopic: 'Food',
      );
      expect(deleted.impact.filterTopicBefore, 'Food');
      expect(deleted.impact.filterTopicAfter, isNull);

      final merged = planTopicChange(
        words: words,
        customTopics: {'Food'},
        kind: TopicOperationKind.merge,
        source: 'Food',
        target: 'Ăn uống',
        filterTopic: 'Food',
      );
      expect(merged.impact.filterTopicAfter, 'Ăn uống');

      final untouched = planTopicChange(
        words: words,
        customTopics: {},
        kind: TopicOperationKind.delete,
        source: 'Food',
        filterTopic: 'Other',
      );
      expect(untouched.impact.filterTopicAfter, 'Other');
    });

    test('impact phạm vi ôn tập: bỏ nguồn / hết chủ đề ⇒ tất cả / thêm đích',
        () {
      final words = [_word('a', ['Food'])];
      final dropped = planTopicChange(
        words: words,
        customTopics: {},
        kind: TopicOperationKind.delete,
        source: 'Food',
        reviewTopicScope: ReviewTopicScope.of(['Food', 'Travel']),
      );
      expect(dropped.impact.scopeChanged, isTrue);
      expect(dropped.impact.scopeAfter.topics, {'Travel'});
      expect(dropped.impact.scopeBecomesAll, isFalse);

      final only = planTopicChange(
        words: words,
        customTopics: {},
        kind: TopicOperationKind.delete,
        source: 'Food',
        reviewTopicScope: ReviewTopicScope.of(['Food']),
      );
      expect(only.impact.scopeAfter.isAll, isTrue);
      expect(only.impact.scopeBecomesAll, isTrue);

      final merged = planTopicChange(
        words: words,
        customTopics: {},
        kind: TopicOperationKind.merge,
        source: 'Food',
        target: 'Ăn uống',
        reviewTopicScope: ReviewTopicScope.of(['Food']),
      );
      expect(merged.impact.scopeAfter.topics, {'Ăn uống'});
    });

    test('sameTopicList: so nguyên văn theo thứ tự, null == rỗng', () {
      expect(sameTopicList(['a', 'b'], ['a', 'b']), isTrue);
      expect(sameTopicList(['a', 'b'], ['b', 'a']), isFalse);
      expect(sameTopicList(null, <String>[]), isTrue);
      expect(sameTopicList(['a'], ['a', 'a']), isFalse);
    });
  });

  group('VOCAB-TOPIC-MANAGE-001: provider + Hive thật (journal bền vững)', () {
    late Directory root;
    late VocabularyProvider provider;

    setUpAll(() async {
      root = await Directory.systemTemp.createTemp('vocab-topic-manage-');
      Hive.init(root.path);
      await VocabularyProvider.ensureBoxOpen();
      final settings = await Hive.openBox('settings');
      await settings.put('ipa_save_source', 'off');
    });

    tearDownAll(() async {
      await Hive.close();
      try {
        await root.delete(recursive: true);
      } catch (_) {}
    });

    Future<void> seed() async {
      provider.addWord(_word('a', ['Food'], text: 'rice'));
      provider.addWord(_word('b', ['Food', 'Travel'], text: 'sushi'));
      provider.addWord(_word('c', ['Travel'], text: 'train'));
      await provider.flushPendingWordSaves();
    }

    // Trong closure của group không khai được getter ⇒ dùng hàm lồng.
    Box<String> wordBox() => Hive.box<String>('vocabulary_v2');

    List<String> topicsOf(String id) =>
        WordEntry.fromJson(
                jsonDecode(wordBox().get(id)!) as Map<String, dynamic>)
            .topics
            .toList();

    String opStatus(String id) {
      final raw = Hive.box<String>('vocab_topic_ops_v1').get(id);
      expect(raw, isNotNull, reason: 'journal $id phải còn trong box');
      return (jsonDecode(raw!) as Map)['status'] as String;
    }

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      provider = VocabularyProvider();
    });

    tearDown(() async {
      if (Hive.isBoxOpen('vocabulary_v2')) await wordBox().clear();
      if (Hive.isBoxOpen('vocab_topic_ops_v1')) {
        await Hive.box<String>('vocab_topic_ops_v1').clear();
      }
      provider.dispose();
    });

    test('xoá chủ đề: gỡ nhãn, giữ từ + nghĩa + lịch sử ôn, journal applied',
        () async {
      await seed();
      final understandBefore = provider.allWords
          .firstWhere((w) => w.id == 'a')
          .understandData!
          .nextReview;

      final result = await provider.deleteTopic('Food');
      expect(result.ok, isTrue);
      expect(result.journal, isNotNull);
      expect(opStatus(result.journal!.id),
          TopicOperationJournal.statusApplied);
      expect(provider.latestUndoableTopicOperation?.id, result.journal!.id);

      // Bộ nhớ: nhãn gỡ đúng chỗ, thứ tự giữ nguyên, từ không mất.
      expect(provider.allWords.map((w) => w.id), containsAll(['a', 'b', 'c']));
      expect(provider.allWords.firstWhere((w) => w.id == 'a').topics, isEmpty);
      expect(provider.allWords.firstWhere((w) => w.id == 'b').topics,
          ['Travel']);
      expect(provider.allWords.firstWhere((w) => w.id == 'c').topics,
          ['Travel']);
      // Hive thật đã ghi.
      expect(topicsOf('a'), isEmpty);
      expect(topicsOf('b'), ['Travel']);
      // Lịch sử SM-2 không đổi.
      expect(
          provider.allWords
              .firstWhere((w) => w.id == 'a')
              .understandData!
              .nextReview,
          understandBefore);
    });

    test('hoàn tác bền vững: phục hồi nhãn + thứ tự, đánh dấu rolledBack',
        () async {
      await seed();
      final result = await provider.deleteTopic('Food');
      final undone = await provider.undoTopicOperation(result.journal!.id);
      expect(undone.ok, isTrue);
      expect(opStatus(result.journal!.id),
          TopicOperationJournal.statusRolledBack);
      expect(provider.allWords.firstWhere((w) => w.id == 'a').topics,
          ['Food']);
      expect(provider.allWords.firstWhere((w) => w.id == 'b').topics,
          ['Food', 'Travel']);
      expect(topicsOf('b'), ['Food', 'Travel']);
      expect(provider.latestUndoableTopicOperation, isNull);
      // Undo lần hai trên cùng lượt: stale, không ghi thêm gì.
      final again = await provider.undoTopicOperation(result.journal!.id);
      expect(again.ok, isFalse);
      expect(again.failure, TopicMutationFailure.stale);
    });

    test('gộp sang đích có sẵn qua provider: khử trùng + metadata', () async {
      await seed();
      await provider.addCustomTopic('Food', select: false);
      final result = await provider.mergeTopic('Food', 'Travel');
      expect(result.ok, isTrue);
      expect(provider.allWords.firstWhere((w) => w.id == 'a').topics,
          ['Travel']);
      expect(provider.allWords.firstWhere((w) => w.id == 'b').topics,
          ['Travel']);
      expect(provider.allWords.firstWhere((w) => w.id == 'c').topics,
          ['Travel']);
      expect(provider.isCustomTopic('Food'), isFalse);
      expect(topicsOf('a'), ['Travel']);
    });

    test(
        'hoàn tác GIỮ chủ đề khác tạo sau thao tác (delta metadata — HUB '
        'blocker 1: trước đây clear() toàn bộ metadata xoá mất chủ đề mới)',
        () async {
      await seed();
      await provider.addCustomTopic('Đã học', select: false);
      final result = await provider.deleteTopic('Food');
      expect(result.ok, isTrue);
      // Người dùng tạo thêm chủ đề khác SAU khi xoá, trước khi hoàn tác.
      await provider.addCustomTopic('Món mới', select: false);
      final undone = await provider.undoTopicOperation(result.journal!.id);
      expect(undone.ok, isTrue);
      // Chủ đề mới KHÔNG bị xoá; 'Food' trở lại là chủ đề (qua nhãn từ đã
      // hoàn tác — nó không từng nằm trong metadata nên undo không thêm lại).
      expect(provider.isCustomTopic('Món mới'), isTrue);
      expect(provider.isCustomTopic('Đã học'), isTrue);
      expect(provider.allTopics, contains('Food'));
      expect(topicsOf('b'), ['Food', 'Travel']);
      expect(opStatus(result.journal!.id),
          TopicOperationJournal.statusRolledBack);
    });

    test('hoàn tác gộp đích mới: bỏ đúng đích khỏi metadata, giữ chủ đề khác',
        () async {
      await seed();
      await provider.addCustomTopic('Đã học', select: false);
      final result = await provider.mergeTopic('Food', 'Ăn uống');
      expect(result.ok, isTrue);
      await provider.addCustomTopic('Món mới', select: false);
      final undone = await provider.undoTopicOperation(result.journal!.id);
      expect(undone.ok, isTrue);
      expect(provider.isCustomTopic('Ăn uống'), isFalse);
      expect(provider.isCustomTopic('Đã học'), isTrue);
      expect(provider.isCustomTopic('Món mới'), isTrue);
      expect(provider.allWords.firstWhere((w) => w.id == 'a').topics,
          ['Food']);
      expect(topicsOf('b'), ['Food', 'Travel']);
    });

    test('gộp sang đích mới: thêm customTopics, từ giữ vị trí nhãn', () async {
      await seed();
      final result = await provider.mergeTopic('Food', 'Ăn uống');
      expect(result.ok, isTrue);
      expect(result.journal!.plan.targetIsNew, isTrue);
      expect(provider.allWords.firstWhere((w) => w.id == 'a').topics,
          ['Ăn uống']);
      expect(provider.allWords.firstWhere((w) => w.id == 'b').topics,
          ['Ăn uống', 'Travel']);
      expect(provider.isCustomTopic('Ăn uống'), isTrue);
      expect(provider.allTopics, contains('Ăn uống'));
      expect(topicsOf('b'), ['Ăn uống', 'Travel']);
    });

    test('xoá chủ đề custom không có từ: chỉ bỏ tên khỏi metadata', () async {
      await seed();
      await provider.addCustomTopic('Đã học', select: false);
      final result = await provider.deleteTopic('Đã học');
      expect(result.ok, isTrue);
      expect(provider.isCustomTopic('Đã học'), isFalse);
      expect(provider.allWords, hasLength(3));
      expect(result.journal!.plan.changes, isEmpty);
    });

    test('stale khi dữ liệu đã phân nhánh khỏi before (bộ nhớ + Hive raw)',
        () async {
      await seed();
      // Kẻ khác sửa một từ sau lúc xem trước (chỉ bộ nhớ).
      provider.allWords.firstWhere((e) => e.id == 'a').topics = [
        'Food',
        'Spice'
      ];
      var result = await provider.deleteTopic('Food');
      expect(result.ok, isFalse);
      expect(result.failure, TopicMutationFailure.stale);
      // Hive raw không bị đụng.
      expect(topicsOf('a'), ['Food']);

      // Nạp lại từ Hive (giả lập app đọc lại) rồi làm Hive raw phân nhánh
      // trong khi bộ nhớ nguyên vẹn.
      await provider.loadData();
      final raw =
          Map<String, dynamic>.from(jsonDecode(wordBox().get('a')!) as Map);
      raw['topics'] = ['Food', 'Spice'];
      await wordBox().put('a', jsonEncode(raw));
      result = await provider.deleteTopic('Food');
      expect(result.ok, isFalse);
      expect(result.failure, TopicMutationFailure.stale);
      expect(topicsOf('a'), ['Food', 'Spice']);
    });

    test('tuần tự hoá: hai lượt xoá đồng thời chạy nối tiếp, cả hai thành công',
        () async {
      await seed();
      final results = await Future.wait(
          [provider.deleteTopic('Food'), provider.deleteTopic('Travel')]);
      expect(results[0].ok, isTrue);
      expect(results[1].ok, isTrue);
      expect(provider.allWords.firstWhere((w) => w.id == 'a').topics, isEmpty);
      expect(provider.allWords.firstWhere((w) => w.id == 'b').topics, isEmpty);
      expect(provider.allWords.firstWhere((w) => w.id == 'c').topics, isEmpty);
    });

    test('xoá cùng chủ đề lần hai: từ chối, không crash', () async {
      await seed();
      final first = await provider.deleteTopic('Food');
      expect(first.ok, isTrue);
      final second = await provider.deleteTopic('Food');
      expect(second.ok, isFalse);
      expect(second.planFailure, TopicPlanFailure.sourceMissing);
    });

    test('restart gặp pending giữa lô: rollback fail-closed phần đã ghi',
        () async {
      await seed();
      // Giả lập kill giữa lô: journal pending đã ghi, một entry đã kịp ghi
      // nhãn after xuống Hive raw, entry kia chưa.
      final plan = provider.previewTopicChange(
          kind: TopicOperationKind.delete, source: 'Food');
      expect(plan.affectedWordCount, 2);
      final op = TopicOperationJournal(
        id: 'op-killed',
        plan: plan,
        status: TopicOperationJournal.statusPending,
        createdAt: DateTime.now(),
      );
      await Hive.box<String>('vocab_topic_ops_v1')
          .put(op.id, jsonEncode(op.toJson()));
      final raw =
          Map<String, dynamic>.from(jsonDecode(wordBox().get('b')!) as Map);
      raw['topics'] = ['Travel'];
      await wordBox().put('b', jsonEncode(raw));
      expect(topicsOf('a'), ['Food']);
      expect(topicsOf('b'), ['Travel']);

      final fresh = VocabularyProvider();
      addTearDown(fresh.dispose);
      await fresh.loadData();
      // Fail-closed: cả hai entry trở về before, journal rolledBack.
      expect(fresh.allWords.firstWhere((w) => w.id == 'a').topics, ['Food']);
      expect(fresh.allWords.firstWhere((w) => w.id == 'b').topics,
          ['Food', 'Travel']);
      expect(topicsOf('b'), ['Food', 'Travel']);
      expect(opStatus('op-killed'), TopicOperationJournal.statusRolledBack);
      // Rollback không phải lượt ứng dụng nên không còn gì để undo.
      expect(fresh.latestUndoableTopicOperation, isNull);
    });

    test('journal failed (rollback cũng lỗi) được thử lại khi restart',
        () async {
      await seed();
      final plan = provider.previewTopicChange(
          kind: TopicOperationKind.delete, source: 'Food');
      final op = TopicOperationJournal(
        id: 'op-failed',
        plan: plan,
        status: TopicOperationJournal.statusFailed,
        createdAt: DateTime.now(),
      );
      await Hive.box<String>('vocab_topic_ops_v1')
          .put(op.id, jsonEncode(op.toJson()));
      // Giả lỗi nặng hơn: cả hai entry đã kịp ghi after nhưng rollback chết.
      for (final (id, after) in [('a', <String>[]), ('b', ['Travel'])]) {
        final raw = Map<String, dynamic>.from(jsonDecode(wordBox().get(id)!)
            as Map);
        raw['topics'] = after;
        await wordBox().put(id, jsonEncode(raw));
      }

      final fresh = VocabularyProvider();
      addTearDown(fresh.dispose);
      await fresh.loadData();
      expect(fresh.allWords.firstWhere((w) => w.id == 'a').topics, ['Food']);
      expect(fresh.allWords.firstWhere((w) => w.id == 'b').topics,
          ['Food', 'Travel']);
      expect(opStatus('op-failed'), TopicOperationJournal.statusRolledBack);
    });

    test('bộ lọc WordList đi theo lượt xoá và hoàn tác đúng', () async {
      await seed();
      provider.setFilterTopic('Food');
      final result = await provider.deleteTopic('Food');
      expect(result.ok, isTrue);
      expect(provider.filterTopic, isNull);
      await provider.undoTopicOperation(result.journal!.id);
      expect(provider.filterTopic, 'Food');
    });

    test('bộ lọc WordList đi theo lượt gộp sang đích', () async {
      await seed();
      provider.setFilterTopic('Food');
      final result = await provider.mergeTopic('Food', 'Ăn uống');
      expect(result.ok, isTrue);
      expect(provider.filterTopic, 'Ăn uống');
    });

    test('phạm vi ôn tập: xoá nguồn trong phạm vi nhiều chủ đề', () async {
      await seed();
      provider.setReviewTopicScope(ReviewTopicScope.of(['Food', 'Travel']));
      final result = await provider.deleteTopic('Food');
      expect(result.ok, isTrue);
      expect(provider.reviewTopicScope.topics, {'Travel'});
    });

    test('phạm vi ôn tập: xoá chủ đề duy nhất ⇒ trở về tất cả', () async {
      await seed();
      provider.setReviewTopicScope(ReviewTopicScope.of(['Food']));
      final result = await provider.deleteTopic('Food');
      expect(result.ok, isTrue);
      expect(provider.reviewTopicScope.isAll, isTrue);
    });

    test('phạm vi ôn tập: gộp đưa đích vào phạm vi', () async {
      await seed();
      provider.setReviewTopicScope(ReviewTopicScope.of(['Food']));
      final result = await provider.mergeTopic('Food', 'Ăn uống');
      expect(result.ok, isTrue);
      expect(provider.reviewTopicScope.topics, {'Ăn uống'});
    });

    test(
        'HUB (2027-01-01): phân nhánh TRƯỚC Undo ⇒ stale, KHÔNG partial-write, '
        'KHÔNG khóa vĩnh viễn — pre-check chặn trước khi ghi ý định', () async {
      await seed();
      final result = await provider.deleteTopic('Food');
      expect(result.ok, isTrue);
      final op = result.journal!;
      // Sync/người dùng sửa một từ khác cả before lẫn after sau lô.
      provider.allWords.firstWhere((e) => e.id == 'b').topics = ['Spice'];
      final undo = await provider.undoTopicOperation(op.id);
      expect(undo.ok, isFalse);
      expect(undo.failure, TopicMutationFailure.stale);
      // KHÔNG sửa từ nào ở storage (raw vẫn ở trạng thái after của lô —
      // 'Spice' chỉ nằm ở bộ nhớ chưa được ai lưu), journal còn
      // `applied`, phiên KHÔNG khóa — không partial-write.
      expect(topicsOf('a'), isEmpty);
      expect(topicsOf('b'), ['Travel']);
      expect(opStatus(op.id), TopicOperationJournal.statusApplied);
      expect(provider.topicOpsLocked, isFalse);
      expect(provider.latestUndoableTopicOperation?.id, op.id);
      // Từ chưa lệch vẫn undo được bình thường ở lượt khác.
      final other = await provider.deleteTopic('Travel');
      expect(other.ok, isTrue);
      expect(provider.allWords.firstWhere((w) => w.id == 'a').topics, isEmpty);
    });

    test(
        'HUB (2027-01-01): failpoint lỗi ghi THẬT sau ≥1 lần ghi thành công '
        'giữa undo ⇒ undoing + khóa; mở lại phục hồi xong và mở khóa', () async {
      await seed();
      await provider.addCustomTopic('Food', select: false);
      final result = await provider.deleteTopic('Food');
      expect(result.ok, isTrue);
      final op = result.journal!;
      // Giả đĩa đầy: ném lỗi ghi sau khi ghi thành công ĐÚNG 1 entry
      // (undo chạy đảo thứ tự ⇒ 'b' hoàn tác xong, 'a' chưa).
      provider.debugTopicWriteFailAfterN = 1;
      final undo = await provider.undoTopicOperation(op.id);
      expect(undo.ok, isFalse);
      expect(undo.failure, TopicMutationFailure.write);
      // Nửa vời CÓ THẬT trên đường ghi: 'b' đã về before xuống Hive raw,
      // 'a' còn ở after; metadata chưa áp delta (đang sau lượt xoá).
      expect(topicsOf('b'), ['Food', 'Travel']);
      expect(topicsOf('a'), isEmpty);
      expect(provider.isCustomTopic('Food'), isFalse);
      expect(opStatus(op.id), TopicOperationJournal.statusUndoing);
      expect(provider.topicOpsLocked, isTrue);

      // Mở lại app (loadData chạy recovery): 'b' đã before ⇒ bỏ qua,
      // 'a' hoàn tác, metadata áp delta ⇒ rolledBack + MỞ KHÓA.
      await provider.loadData();
      expect(opStatus(op.id), TopicOperationJournal.statusRolledBack);
      expect(provider.allWords.firstWhere((w) => w.id == 'a').topics,
          ['Food']);
      expect(provider.allWords.firstWhere((w) => w.id == 'b').topics,
          ['Food', 'Travel']);
      expect(topicsOf('a'), ['Food']);
      expect(topicsOf('b'), ['Food', 'Travel']);
      expect(provider.isCustomTopic('Food'), isTrue);
      expect(provider.topicOpsLocked, isFalse);
      // Mở khóa xong, thao tác mới chạy lại bình thường.
      final merge = await provider.mergeTopic('Travel', 'Đi lại');
      expect(merge.ok, isTrue);
    });

    test(
        'HUB: addCustomTopic/removeCustomTopic xen kẽ lượt xoá — nối chung '
        'hàng đợi, kết quả tất định, không mất tên trái ý', () async {
      await seed();
      // Bắt lượt xoá rồi gọi addCustomTopic CÙNG TÊN khi lượt đang bay:
      // add nối sau lượt xoá ⇒ Food bị gỡ khỏi metadata rồi được thêm lại.
      final deleteFuture = provider.deleteTopic('Food');
      final addFuture = provider.addCustomTopic('Food');
      final result = await deleteFuture;
      await addFuture;
      expect(result.ok, isTrue);
      expect(provider.isCustomTopic('Food'), isTrue);
      expect(topicsOf('a'), isEmpty);
      expect(provider.topicOpsLocked, isFalse);

      // Thứ tự ngược: thêm trước, xoá sau ⇒ tên bị gỡ khỏi metadata.
      await provider.addCustomTopic('Food');
      final second = await provider.deleteTopic('Food');
      expect(second.ok, isTrue);
      expect(provider.isCustomTopic('Food'), isFalse);

      // removeCustomTopic xen kẽ mergeTopic: nối hàng đợi, không va chạm.
      await provider.addCustomTopic('Travel', select: false);
      final mergeFuture = provider.mergeTopic('Travel', 'Đi lại');
      final removeFuture = provider.removeCustomTopic('Travel');
      final merged = await mergeFuture;
      await removeFuture;
      expect(merged.ok, isTrue);
      expect(provider.isCustomTopic('Travel'), isFalse);
      expect(provider.isCustomTopic('Đi lại'), isTrue);
      expect(topicsOf('b'), ['Đi lại']);
      expect(provider.topicOpsLocked, isFalse);
    });

    test(
        'HUB: loadData/sync reload giữa lượt đang ghi — recovery nối hàng '
        'đợi, không va chạm lượt applied, dữ liệu kết thúc nhất quán', () async {
      await seed();
      final deleteFuture = provider.deleteTopic('Food');
      final reloadFuture = provider.loadData();
      final result = await deleteFuture;
      await reloadFuture;
      expect(result.ok, isTrue);
      // Recovery chạy SAU lượt: lượt đã applied ⇒ bỏ qua, không rollback oan.
      expect(opStatus(result.journal!.id),
          TopicOperationJournal.statusApplied);
      expect(topicsOf('a'), isEmpty);
      expect(topicsOf('b'), ['Travel']);
      expect(provider.allWords.firstWhere((w) => w.id == 'a').topics, isEmpty);
      expect(provider.allWords.firstWhere((w) => w.id == 'b').topics,
          ['Travel']);
      expect(provider.topicOpsLocked, isFalse);
    });

    test('previewTopicChange từ provider khớp dữ liệu phiên', () async {
      await seed();
      final plan = provider.previewTopicChange(
          kind: TopicOperationKind.delete, source: 'Food');
      expect(plan.affectedWordCount, 2);
      expect(
          () => provider.previewTopicChange(
              kind: TopicOperationKind.merge,
              source: 'Food',
              target: 'Food'),
          throwsA(isA<TopicPlanException>()));
    });

    test(
        'kill giữa undo (journal `undoing`): restart TIẾP TỤC hoàn tác — '
        'từ + metadata, giữ chủ đề khác (HUB blocker 2)', () async {
      await seed();
      await provider.addCustomTopic('Food', select: false);
      final result = await provider.deleteTopic('Food');
      expect(result.ok, isTrue);
      await provider.addCustomTopic('Món mới', select: false);
      final op = result.journal!;

      // Giả lập kill NGAY SAU khi ghi ý định `undoing`, trước khi trả dữ
      // liệu: 'a' đã kịp được hoàn tác (before), 'b' chưa; metadata còn ở
      // trạng thái sau thao tác (Food bị bỏ) + chủ đề người dùng thêm.
      await Hive.box<String>('vocab_topic_ops_v1').put(
        op.id,
        jsonEncode(
            op.copyWith(status: TopicOperationJournal.statusUndoing)
                .toJson()),
      );
      final rawA =
          Map<String, dynamic>.from(jsonDecode(wordBox().get('a')!) as Map);
      rawA['topics'] = ['Food'];
      await wordBox().put('a', jsonEncode(rawA));
      await Hive.box<String>('vocabulary_meta')
          .put('custom_topics', jsonEncode(['Món mới']));

      final fresh = VocabularyProvider();
      addTearDown(fresh.dispose);
      await fresh.loadData();
      // Idempotent tiếp tục hoàn tác: 'a' đã before ⇒ bỏ qua, 'b' trả về.
      expect(fresh.allWords.firstWhere((w) => w.id == 'a').topics, ['Food']);
      expect(fresh.allWords.firstWhere((w) => w.id == 'b').topics,
          ['Food', 'Travel']);
      expect(topicsOf('b'), ['Food', 'Travel']);
      // Metadata: Food trả về, Món mới được bảo toàn.
      expect(fresh.isCustomTopic('Food'), isTrue);
      expect(fresh.isCustomTopic('Món mới'), isTrue);
      expect(opStatus(op.id), TopicOperationJournal.statusRolledBack);
      expect(fresh.latestUndoableTopicOperation, isNull);
    });

    test('kill giữa undo khi CHƯA đụng dữ liệu: recovery hoàn tất tất cả',
        () async {
      await seed();
      await provider.addCustomTopic('Food', select: false);
      final result = await provider.deleteTopic('Food');
      expect(result.ok, isTrue);
      final op = result.journal!;
      await Hive.box<String>('vocab_topic_ops_v1').put(
        op.id,
        jsonEncode(
            op.copyWith(status: TopicOperationJournal.statusUndoing)
                .toJson()),
      );
      // Chưa đụng từ nào — recovery chạy reverse trên trạng thái after.
      final fresh = VocabularyProvider();
      addTearDown(fresh.dispose);
      await fresh.loadData();
      expect(fresh.allWords.firstWhere((w) => w.id == 'a').topics, ['Food']);
      expect(fresh.allWords.firstWhere((w) => w.id == 'b').topics,
          ['Food', 'Travel']);
      expect(topicsOf('a'), ['Food']);
      expect(fresh.isCustomTopic('Food'), isTrue);
      expect(opStatus(op.id), TopicOperationJournal.statusRolledBack);
    });

    test(
        'journal hỏng: từ chối thao tác mới, lượt đọc được vẫn được phục hồi, '
        'không tự sửa bản hỏng (HUB: đừng gọi fail-closed nếu vẫn tiếp tục sửa)',
        () async {
      await seed();
      // Một lượt pending ĐỌC ĐƯỢC (giả lập kill giữa lượt khác) + bản hỏng.
      final plan = provider.previewTopicChange(
          kind: TopicOperationKind.delete, source: 'Travel');
      final op = TopicOperationJournal(
        id: 'op-pending',
        plan: plan,
        status: TopicOperationJournal.statusPending,
        createdAt: DateTime.now(),
      );
      await Hive.box<String>('vocab_topic_ops_v1')
          .put(op.id, jsonEncode(op.toJson()));
      await Hive.box<String>('vocab_topic_ops_v1').put('junk', '{not-json');

      expect(provider.unreadableTopicOps, 1);
      final refused = await provider.deleteTopic('Food');
      expect(refused.ok, isFalse);
      expect(refused.failure, TopicMutationFailure.stale);
      final refusedUndo =
          await provider.undoTopicOperation('không-tồn-tại');
      expect(refusedUndo.ok, isFalse);
      expect(refusedUndo.failure, TopicMutationFailure.stale);

      // Restart: lượt pending đọc được vẫn được rollback idempotent (dữ
      // liệu đã ở before ⇒ bỏ qua, đánh dấu rolledBack); bản hỏng giữ
      // nguyên và thao tác chủ đề VẪN bị chặn.
      await provider.loadData();
      expect(opStatus('op-pending'),
          TopicOperationJournal.statusRolledBack);
      expect(topicsOf('b'), ['Food', 'Travel']);
      expect(provider.unreadableTopicOps, 1);
      final stillRefused = await provider.mergeTopic('Travel', 'Khác');
      expect(stillRefused.ok, isFalse);
      expect(stillRefused.failure, TopicMutationFailure.stale);
    });

    test('undo trên lượt đang `undoing`: không áp dụng hai lần', () async {
      await seed();
      final result = await provider.deleteTopic('Food');
      expect(result.ok, isTrue);
      // Mô phỏng trạng thái sau kill giữa undo: journal đã `undoing`.
      await Hive.box<String>('vocab_topic_ops_v1').put(
        result.journal!.id,
        jsonEncode(result.journal!
            .copyWith(status: TopicOperationJournal.statusUndoing)
            .toJson()),
      );
      // undoTopicOperation chỉ nhận lượt `applied` ⇒ từ chối, không ghi gì.
      final again =
          await provider.undoTopicOperation(result.journal!.id);
      expect(again.ok, isFalse);
      expect(again.failure, TopicMutationFailure.stale);
      // Dữ liệu còn nguyên ở after (undo chưa chạy) — recovery sẽ hoàn tất.
      expect(topicsOf('a'), isEmpty);
    });
  });

  // Bảng chỉ chứng minh luồng xem-trước → xác-nhận → gọi đúng thao tác
  // (provider giả, không Hive/plugin trong vùng testWidgets); đường dữ
  // liệu thật đã được kiểm ở group provider phía trên (test() thường).
  group('VOCAB-TOPIC-MANAGE-001: bảng quản lý chủ đề (widget, provider giả)', () {
    // KHÔNG Hive, KHÔNG plugin, KHÔNG timer thật trong isolate widget:
    // dữ liệu nạp thẳng vào bộ nhớ qua `allWords` (addWord sẽ đụng Hive).
    // Mọi thao tác ghi thật đã được chứng minh ở group provider (test thường).
    late _SheetFakeProvider provider;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      provider = _SheetFakeProvider();
    });

    tearDown(() {
      provider.dispose();
    });

    /// Bơm đủ khung hình cho chuyển động modal nhưng CÓ TRẦN — không
    /// pumpAndSettle vô hạn (mọi ca treo sẽ thành assertion đo được).
    Future<void> pumpFor(WidgetTester tester) async {
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> pumpSheet(WidgetTester tester) async {
      await tester.pumpWidget(
        ChangeNotifierProvider<VocabularyProvider>.value(
          value: provider,
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('en'),
            theme: ThemeData.dark(),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () =>
                      showTopicManageSheet(context, provider: provider),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await pumpFor(tester);
    }

    Future<void> settleToPreview(WidgetTester tester, String topic) async {
      await pumpSheet(tester);
      await tester.tap(find.byKey(ValueKey('topic-manage-delete:$topic')));
      await pumpFor(tester);
      await tester.tap(find.byKey(const Key('topic-manage-preview')));
      await pumpFor(tester);
    }

    testWidgets('liệt kê chủ đề + số từ; đóng không ghi gì', (tester) async {
      provider.allWords.add(_word('a', ['Food'], text: 'rice'));
      provider.allWords.add(_word('b', ['Food', 'Travel'], text: 'sushi'));
      await pumpSheet(tester);
      expect(find.byKey(const Key('topic-manage-close')), findsOneWidget);
      expect(find.text('Food'), findsOneWidget);
      expect(find.text('Travel'), findsOneWidget);
      expect(find.text('2 words'), findsOneWidget);
      expect(find.text('1 words'), findsOneWidget);
      await tester.tap(find.byKey(const Key('topic-manage-close')));
      await pumpFor(tester);
      expect(provider.allWords.firstWhere((w) => w.id == 'a').topics,
          ['Food']);
      expect(provider.deleteCalls, isEmpty);
      expect(provider.mergeTargets, isEmpty);
    });

    testWidgets('xoá: xem trước báo số từ chịu tác động, xác nhận gọi provider',
        (tester) async {
      provider.allWords.add(_word('a', ['Food'], text: 'rice'));
      provider.allWords.add(_word('b', ['Food', 'Travel'], text: 'sushi'));
      await settleToPreview(tester, 'Food');
      expect(find.textContaining('words affected'), findsOneWidget);
      expect(find.textContaining('Food'), findsWidgets);

      await tester.tap(find.byKey(const Key('topic-manage-confirm')));
      await pumpFor(tester);
      // Bảng đóng sau khi thao tác thành công; provider nhận đúng nguồn.
      expect(find.byKey(const Key('topic-manage-close')), findsNothing);
      expect(provider.deleteCalls, ['Food']);
      expect(provider.allWords.firstWhere((w) => w.id == 'a').topics, isEmpty);
      expect(provider.allWords.firstWhere((w) => w.id == 'b').topics,
          ['Travel']);
    });

    testWidgets('Hủy ở bước xem trước không gọi provider', (tester) async {
      provider.allWords.add(_word('a', ['Food'], text: 'rice'));
      await settleToPreview(tester, 'Food');
      await tester.tap(find.byKey(const Key('topic-manage-cancel')));
      await pumpFor(tester);
      expect(provider.allWords.firstWhere((w) => w.id == 'a').topics,
          ['Food']);
      expect(provider.deleteCalls, isEmpty);
      expect(provider.mergeTargets, isEmpty);
    });

    testWidgets('gộp: chọn đích mới, xem trước rồi xác nhận', (tester) async {
      provider.allWords.add(_word('a', ['Food'], text: 'rice'));
      await pumpSheet(tester);
      await tester.tap(find.byKey(const Key('topic-manage-merge:Food')));
      await pumpFor(tester);
      await tester.tap(find.byKey(const Key('topic-merge-new')));
      await pumpFor(tester);
      await tester.enterText(
          find.byKey(const Key('topic-merge-target-input')), 'Ăn uống');
      await pumpFor(tester);
      await tester.tap(find.byKey(const Key('topic-manage-preview')));
      await pumpFor(tester);
      expect(find.textContaining('words affected'), findsOneWidget);
      expect(find.textContaining('Ăn uống'), findsWidgets);

      await tester.tap(find.byKey(const Key('topic-manage-confirm')));
      await pumpFor(tester);
      expect(provider.mergeTargets, ['Ăn uống']);
      expect(provider.allWords.firstWhere((w) => w.id == 'a').topics,
          ['Ăn uống']);
    });

    testWidgets('gộp cùng tên nguồn ⇒ chặn ở bước cấu hình', (tester) async {
      provider.allWords.add(_word('a', ['Food'], text: 'rice'));
      await pumpSheet(tester);
      await tester.tap(find.byKey(const Key('topic-manage-merge:Food')));
      await pumpFor(tester);
      await tester.tap(find.byKey(const Key('topic-merge-new')));
      await pumpFor(tester);
      await tester.enterText(
          find.byKey(const Key('topic-merge-target-input')), 'Food');
      await pumpFor(tester);
      await tester.tap(find.byKey(const Key('topic-manage-preview')));
      await pumpFor(tester);
      // Chưa sang được bước xem trước: vẫn còn nút preview.
      expect(find.byKey(const Key('topic-manage-preview')), findsOneWidget);
      expect(find.textContaining('differ from the source'), findsOneWidget);
      expect(provider.mergeTargets, isEmpty);
    });

    testWidgets('ghi lỗi (stale): bảng KHÔNG đóng, hiện thông báo sửa lại',
        (tester) async {
      provider.allWords.add(_word('a', ['Food'], text: 'rice'));
      await settleToPreview(tester, 'Food');
      provider.nextFailure = TopicMutationFailure.stale;
      await tester.tap(find.byKey(const Key('topic-manage-confirm')));
      await pumpFor(tester);
      // Bảng còn mở để người dùng xem lại.
      expect(find.byKey(const Key('topic-manage-close')), findsOneWidget);
      expect(find.textContaining('review and try again'), findsOneWidget);
    });
  });
}
