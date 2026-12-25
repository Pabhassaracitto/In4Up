// VOCAB-TOPIC-REVIEW-001 (THƯ-34) — ôn wordlist theo chủ đề.
//
// Kiểm trên luồng production: `ReviewTab`, `MemoryTopBar` → Cài đặt ôn tập →
// `MemoryController.startReview`. Không mở Hive (ghi kho lỗi được provider bắt).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/models/review_topic_scope.dart';
import 'package:in4up/models/word_entry.dart';
import 'package:in4up/providers/vocabulary_bridge.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:in4up/screens/memory_mode/controllers/memory_controller.dart';
import 'package:in4up/screens/memory_mode/models/memory_item.dart';
import 'package:in4up/screens/memory_mode/models/memory_topic_filter.dart';
import 'package:in4up/screens/memory_mode/models/review_session.dart';
import 'package:in4up/screens/memory_mode/widgets/memory_top_bar.dart';
import 'package:in4up/core/navigation/shell_navigation_request.dart';
import 'package:in4up/screens/tools/review_tab.dart';
import 'package:in4up/screens/tools/word_list/word_list_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

SkillReviewData _later() => SkillReviewData(
    nextReview: DateTime.now().add(const Duration(days: 10)));

/// Từ chỉ đến hạn kỹ năng Hiểu (mặt trước hiện chữ); [due] = false: chưa hạn.
WordEntry _word(
  String id,
  List<String> topics, {
  String? text,
  String language = 'en',
  bool due = true,
}) =>
    WordEntry(
      id: id,
      word: text ?? id,
      meaning: 'meaning-$id',
      language: language,
      topics: topics,
      understandData: due ? SkillReviewData() : _later(),
      listenData: _later(),
      readData: _later(),
    );

List<String> _ids(List<ReviewQueueItem> queue) =>
    [for (final item in queue) item.word.id];

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await _settle(tester);
}

Finder _topic(String name) => find.byKey(ValueKey('review-topic:$name'));
final _scopeButton = find.byKey(const Key('review-topic-scope'));
final _apply = find.byKey(const Key('review-topic-apply'));
final _cancel = find.byKey(const Key('review-topic-cancel'));
final _start = find.byKey(const Key('review-settings-start'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late VocabularyProvider provider;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    provider = VocabularyProvider();
  });
  tearDown(() => provider.dispose());

  group('hàng ôn SM-2', () {
    test('tất cả / một / nhiều chủ đề, từ nhiều chủ đề không lặp', () {
      final words = [
        _word('a', ['Food']),
        _word('b', ['Food', 'Travel']),
        _word('c', ['Travel']),
        _word('d', []),
        _word('e', ['Food'], due: false),
      ];
      List<String> ids(ReviewTopicScope scope) =>
          _ids(buildReviewQueue(words, scope: scope))..sort();

      expect(ids(const ReviewTopicScope.all()), ['a', 'b', 'c', 'd']);
      expect(ids(ReviewTopicScope.of(['Food'])), ['a', 'b']);
      expect(ids(ReviewTopicScope.of(['Food', 'Travel'])), ['a', 'b', 'c']);
      expect(ids(ReviewTopicScope.of(['Missing'])), isEmpty);
      expect(
          countDueReviews(words, scope: ReviewTopicScope.of(['Food'])), 2);
      expect(
          buildReviewQueue(words,
              skill: Skill.listen, scope: ReviewTopicScope.of(['Food'])),
          isEmpty);
    });

    test('lọc trước khi cắt giới hạn 20 thẻ', () {
      final words = [
        for (var i = 0; i < 30; i++) _word('other$i', ['Other']),
        _word('wanted', ['Food']),
      ];
      expect(_ids(buildReviewQueue(words)), hasLength(20));
      expect(
          _ids(buildReviewQueue(words, scope: ReviewTopicScope.of(['Food']))),
          ['wanted']);
    });

    test('cùng mặt chữ khác ngôn ngữ, cùng tên chủ đề khác hoa thường', () {
      final words = [
        _word('pi', ['Kinh'], text: 'mata', language: 'pali'),
        _word('es', ['kinh'], text: 'mata', language: 'es'),
        _word('ja', ['Kinh'], text: 'kyo', language: 'ja'),
      ];
      expect(
          _ids(buildReviewQueue(words, scope: ReviewTopicScope.of(['Kinh']))),
          ['pi', 'ja']);
      expect(
          _ids(buildReviewQueue(words, scope: ReviewTopicScope.of(['kinh']))),
          ['es']);
    });

    test('bỏ chọn chủ đề cuối cùng trở về tất cả', () {
      final one = const ReviewTopicScope.all().toggled('Food');
      expect(one.topics, {'Food'});
      expect(one.toggled('Food').isAll, isTrue);
    });
  });

  group('Vườn Nhớ', () {
    MemoryItem item(String id, String word, {List<String> tags = const []}) =>
        MemoryItem(id: id, word: word, createdAt: DateTime(2026), tags: tags);

    test('đọc chủ đề hiện tại của WordList, không đọc tags đã chụp', () {
      final words = [
        _word('a', ['New'], text: 'rice')
      ];
      final stale = item('vocab_a', 'rice', tags: const ['Old']);
      expect(memoryTopicFilter(words, ReviewTopicScope.of(['New']))(stale),
          isTrue);
      expect(memoryTopicFilter(words, ReviewTopicScope.of(['Old']))(stale),
          isFalse);
    });

    test('không kéo thẻ mà điểm sẽ ghi vào từ ngoài phạm vi', () {
      final words = [
        _word('pi', ['Kinh'], text: 'mata', language: 'pali'),
        _word('es', ['Body'], text: 'mata', language: 'es'),
      ];
      final body = memoryTopicFilter(words, ReviewTopicScope.of(['Body']));
      expect(body(item('vocab_pi', 'mata')), isFalse);
      expect(body(item('vocab_es', 'mata')), isTrue);
      // Thẻ không gắn id + mặt chữ trùng hai ngôn ngữ: mơ hồ như lúc chấm
      // (applyMemoryReviewOutcome bỏ qua) nên ẩn khi đang lọc. Thẻ ngoài
      // WordList: chỉ khi ôn tất cả.
      expect(body(item('manual', ' MATA ')), isFalse);
      expect(body(item('manual2', 'unknown')), isFalse);
      expect(
          memoryTopicFilter(words, const ReviewTopicScope.all())(
              item('manual2', 'unknown')),
          isTrue);
    });

    test('thẻ mặt chữ không id: đúng một từ trùng mặt chữ mới theo chủ đề', () {
      final words = [
        _word('solo', ['Body'], text: 'sole'),
        _word('pi', ['Kin'], text: 'mata', language: 'pali'),
        _word('es', ['Body'], text: 'mata', language: 'es'),
      ];
      final body = memoryTopicFilter(words, ReviewTopicScope.of(['Body']));
      // Một từ duy nhất trùng mặt chữ → theo đúng từ đó như lúc chấm điểm.
      expect(body(item('manual', ' Sole ')), isTrue);
      // Hai ngôn ngữ cùng mặt chữ → mơ hồ, ẩn khi đang lọc (ôn tất cả vẫn có).
      expect(body(item('manual2', 'mata')), isFalse);
      expect(
          memoryTopicFilter(words, const ReviewTopicScope.all())(
              item('manual2', 'mata')),
          isTrue);
      // Thẻ gắn id vocab_ vẫn đối chiếu đúng từ bất chấp trùng mặt chữ.
      expect(body(item('vocab_pi', 'mata')), isFalse);
      expect(body(item('vocab_es', 'mata')), isTrue);
    });
  });

  test('phạm vi không lưu qua phiên và không đụng bộ lọc / dữ liệu từ', () {
    final word = _word('a', ['Food']);
    provider.allWords.add(word);
    final before = word.toJson().toString();
    provider.setReviewTopicScope(ReviewTopicScope.of(['Food']));
    expect(provider.filterTopic, isNull);
    expect(word.toJson().toString(), before);

    final restarted = VocabularyProvider();
    expect(restarted.reviewTopicScope.isAll, isTrue);
    restarted.dispose();
  });

  group('ReviewTab', () {
    Future<void> pump(WidgetTester tester) async {
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: provider,
        child: const MaterialApp(home: Scaffold(body: ReviewTab())),
      ));
      await _settle(tester);
    }

    testWidgets('chọn → ôn đúng tập, chỉ đổi tiến độ trong tập, hủy giữ nguyên',
        (tester) async {
      final food = _word('rice', ['Food']);
      final travel = _word('train', ['Travel']);
      provider.allWords.addAll([food, travel]);
      final travelBefore = travel.understandData.toJson().toString();
      await pump(tester);
      expect(find.text('All topics'), findsOneWidget);
      expect(find.text('1/2'), findsOneWidget);

      // Hủy không đổi gì.
      await _tap(tester, _scopeButton);
      await _tap(tester, _topic('Food'));
      await _tap(tester, _cancel);
      expect(provider.reviewTopicScope.isAll, isTrue);
      expect(find.text('1/2'), findsOneWidget);

      await _tap(tester, _scopeButton);
      await _tap(tester, _topic('Food'));
      await _tap(tester, _apply);
      expect(provider.reviewTopicScope.topics, {'Food'});
      expect(find.text('1/1'), findsOneWidget);
      expect(find.text('rice'), findsOneWidget);
      expect(find.text('train'), findsNothing);

      await _tap(tester, find.text('Show answer'));
      await _tap(tester, find.textContaining('Good'));
      expect(food.understandData.totalReviews, 1);
      expect(travel.understandData.toJson().toString(), travelBefore);
      expect(food.topics, ['Food']);

      // Ôn tiếp: hết thẻ trong chủ đề → nói rõ, có lối về ôn tất cả.
      await _tap(tester, find.byIcon(Icons.refresh));
      expect(find.text('No words are due in the selected topics.'),
          findsOneWidget);
      await _tap(tester, find.byKey(const Key('review-all-topics')));
      expect(provider.reviewTopicScope.isAll, isTrue);
      expect(find.text('train'), findsOneWidget);
    });

    testWidgets('chọn nhiều, bỏ chọn, và chủ đề không còn từ vẫn bỏ chọn được',
        (tester) async {
      provider.allWords.addAll([
        _word('rice', ['Food']),
        _word('train', ['Travel']),
        _word('verse', ['Kinh']),
      ]);
      provider.setReviewTopicScope(ReviewTopicScope.of(['Gone']));
      await pump(tester);
      expect(find.byKey(const Key('review-empty')), findsOneWidget);

      await _tap(tester, _scopeButton);
      await _tap(tester, _topic('Gone'));
      await _tap(tester, _topic('Food'));
      await _tap(tester, _topic('Travel'));
      await _tap(tester, _apply);
      expect(provider.reviewTopicScope.topics, {'Food', 'Travel'});
      expect(find.text('2 topics selected'), findsOneWidget);
      expect(find.text('1/2'), findsOneWidget);

      await _tap(tester, _scopeButton);
      await _tap(tester, find.byKey(const Key('review-topic-all')));
      await _tap(tester, _apply);
      expect(find.text('1/3'), findsOneWidget);
    });

    testWidgets('không có thẻ đến hạn: báo rỗng, không báo hoàn thành',
        (tester) async {
      provider.allWords.add(_word('rice', ['Food'], due: false));
      await pump(tester);
      expect(find.text('🎉 No words need review!'), findsOneWidget);
    });

    testWidgets('a11y: nhãn nút, vùng chạm; tên chủ đề không bị dịch',
        (tester) async {
      final semantics = tester.ensureSemantics();
      // Trùng một chuỗi giao diện có bản dịch: vẫn phải hiện nguyên văn.
      provider.allWords.add(_word('rice', ['Cài đặt ôn tập']));
      provider.setReviewTopicScope(ReviewTopicScope.of(['Cài đặt ôn tập']));
      await pump(tester);
      expect(find.text('Cài đặt ôn tập'), findsOneWidget);
      expect(find.bySemanticsLabel('Review topics'), findsOneWidget);
      expect(tester.getSize(_scopeButton).height, greaterThanOrEqualTo(48));
      await _tap(tester, _scopeButton);
      expect(
          tester.getSize(_topic('Cài đặt ôn tập')).height,
          greaterThanOrEqualTo(48));
      expect(tester.getSize(_apply).height, greaterThanOrEqualTo(48));
      semantics.dispose();
    });
  });

  testWidgets('Cài đặt ôn tập: chủ đề quyết định hàng ôn thật của Vườn Nhớ',
      (tester) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final food = _word('rice', ['Food']);
    final travel = _word('train', ['Travel']);
    final idle = _word('verse', ['Kinh'], due: false);
    provider.allWords.addAll([food, travel, idle]);
    VocabularyBridge.init(provider);

    final controller = MemoryController();
    for (var i = 0; !controller.isLoaded && i < 200; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)));
    }
    controller.syncWithVocabulary(provider.allWords);
    expect(controller.allItems, hasLength(3));

    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<VocabularyProvider>.value(value: provider),
        ChangeNotifierProvider<MemoryController>.value(value: controller),
      ],
      child: const MaterialApp(home: Scaffold(body: MemoryTopBar())),
    ));
    await _settle(tester);

    // Chủ đề không có thẻ đến hạn: nói rõ và không cho bắt đầu.
    final settings = find.byKey(const Key('memory-top-review-settings'));
    await _tap(tester, settings);
    await _tap(tester, _scopeButton);
    await _tap(tester, _topic('Kinh'));
    await _tap(tester, _apply);
    expect(find.byKey(const Key('review-settings-empty')), findsOneWidget);
    expect(tester.widget<ElevatedButton>(_start).onPressed, isNull);

    // Đóng bảng = hủy: phạm vi chung không đổi.
    Navigator.of(tester.element(_start)).pop();
    await _settle(tester);
    expect(provider.reviewTopicScope.isAll, isTrue);
    expect(controller.isReviewing, isFalse);

    await _tap(tester, settings);
    await _tap(tester, _scopeButton);
    await _tap(tester, _topic('Food'));
    await _tap(tester, _apply);
    await _tap(tester, _start);
    expect(controller.reviewQueue.map((i) => i.word), ['rice']);
    expect(provider.reviewTopicScope.topics, {'Food'});

    final travelBefore = travel.toJson().toString();
    await controller.gradeCurrentCard(ReviewGrade.good);
    expect(food.understandData.totalReviews, 1);
    expect(travel.toJson().toString(), travelBefore);
    expect(controller.isReviewing, isFalse);

    // Nút ôn nhanh ở thanh trên cũng theo phạm vi: «train» còn đến hạn nhưng
    // ngoài chủ đề nên SRS báo rỗng; Ôn nhanh chỉ lấy thẻ của Food.
    await _tap(tester, find.byIcon(Icons.water_drop));
    expect(controller.isReviewing, isFalse);
    expect(find.text('No words are due in the selected topics.'),
        findsOneWidget);
    await _tap(tester, find.byIcon(Icons.local_fire_department));
    expect(controller.reviewQueue.map((i) => i.word), ['rice']);

    // Trở về tất cả: SRS lại lấy thẻ đến hạn ngoài Food.
    controller.exitReview();
    provider.setReviewTopicScope(const ReviewTopicScope.all());
    await _settle(tester);
    await _tap(tester, find.byIcon(Icons.water_drop));
    expect(controller.reviewQueue.map((i) => i.word), ['train']);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('WordList → chọn chủ đề → mở Ôn tập đúng tập đã lọc',
      (tester) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    ShellNavigationRequest.pending.value = null;
    ShellNavigationRequest.pendingToolId.value = null;

    final food = _word('rice', ['Food']);
    final travel = _word('train', ['Travel']);
    provider.allWords.addAll([food, travel]);
    final travelBefore = travel.toJson().toString();

    final controller = MemoryController();
    for (var i = 0; !controller.isLoaded && i < 200; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)));
    }
    controller.syncWithVocabulary(provider.allWords);

    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<VocabularyProvider>.value(value: provider),
        ChangeNotifierProvider<MemoryController>.value(value: controller),
      ],
      child: const MaterialApp(home: Scaffold(body: WordListScreen())),
    ));
    await _settle(tester);

    // Menu ⋮ của WordList → «Ôn theo chủ đề» → picker → Food → Áp dụng.
    // Chạm thẳng nút ⋮ rồi chọn mục theo icon trường học đặc trưng của nó
    // (find.text không khớp nhãn trong môi trường test này dù menu mở và
    // đủ 6 mục — đã kiểm chứng; icon là dấu hiệu duy nhất của mục đó).
    final overflow = find.byType(PopupMenuButton<String>);
    expect(overflow, findsOneWidget);
    await tester.tap(overflow);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final menuItem = find.ancestor(
      of: find.byIcon(Icons.school_outlined),
      matching: find.byType(PopupMenuItem<String>),
    );
    if (menuItem.evaluate().isEmpty) {
      final texts = find
          .byType(Text)
          .evaluate()
          .map((e) => (e.widget as Text).data)
          .whereType<String>()
          .join(' | ');
      fail('menu ⋮ không có mục school_outlined; items='
          '${find.byType(PopupMenuItem<String>).evaluate().length}; '
          'text=[$texts]');
    }
    await tester.tap(menuItem);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('review-topic-apply')), findsOneWidget,
        reason: 'picker chủ đề phải mở sau khi chọn mục ôn theo chủ đề');
    await _tap(tester, _topic('Food'));
    await _tap(tester, _apply);

    // Yêu cầu mở tool 'review' đã phát tới shell; phạm vi đã vào phiên.
    expect(ShellNavigationRequest.pending.value, ShellNavigationTarget.tool);
    expect(ShellNavigationRequest.pendingToolId.value, 'review');
    expect(provider.reviewTopicScope.topics, {'Food'});
    expect(find.byKey(const Key('review-topic-apply')), findsNothing);

    // Shell mở ReviewTab với đúng phạm vi đó: chỉ thấy từ Food, «1/1»,
    // và từ ngoài phạm vi không bị đụng dữ liệu.
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: provider,
      child: const MaterialApp(home: Scaffold(body: ReviewTab())),
    ));
    await _settle(tester);
    expect(find.text('rice'), findsOneWidget);
    expect(find.text('train'), findsNothing);
    expect(find.text('1/1'), findsOneWidget);
    expect(travel.toJson().toString(), travelBefore);

    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  test('i18n: chuỗi mới đủ 8 locale', () {
    for (final locale in [
      'en', 'hi', 'zh', 'zh_TW', 'si', 'my', 'th', 'ja', //
    ]) {
      for (final text in [
        'Chủ đề ôn tập',
        'Tất cả chủ đề',
        'Đã chọn 2 chủ đề',
        'Ôn theo chủ đề',
        'Ôn tất cả chủ đề',
        'Chưa có chủ đề nào trong WordList.',
        'Mở lại app sẽ trở về ôn tất cả chủ đề.',
        'Không có từ nào đến hạn trong chủ đề đã chọn.',
        'Không có thẻ nào để ôn với lựa chọn này.',
        '🎉 Không có từ nào cần ôn tập!',
      ]) {
        expect(AppUITranslations.translate(text, locale), isNot(text),
            reason: '$locale: $text');
      }
    }
  });
}
