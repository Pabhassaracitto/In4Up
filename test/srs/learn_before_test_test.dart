// test/srs/learn_before_test_test.dart
//
// THƯ-35 · VOCAB-LEARN-FIRST-001 — «Học thẻ trước khi kiểm tra».
//
// Khóa hành vi theo đúng nghiệm thu của thư:
//   1. Mở thẻ ⇒ bước học (từ, nghĩa, ví dụ/nguồn, nghe) — KHÔNG nút chấm;
//   2. Nghe (giả lập qua seam) KHÔNG ghi SRS: tổng lượt ôn, điểm, lịch ôn,
//      số đã ôn hôm nay trước/sau đều y nguyên;
//   3. Thiếu nghĩa/ví dụ ⇒ fallback «Chưa có …»;
//   4. Người học CHỦ ĐỘNG chuyển sang kiểm tra ⇒ đúng UI chấm cũ, chấm thật
//      mới ghi SRS (luồng đánh giá hiện có, không đổi hợp đồng);
//   5. Quay lại bước học / hủy phiên được, không để lại lượt ôn;
//   6. Tắt cài đặt ⇒ quay về hành vi cũ (vào thẳng kiểm tra).
//
// Test chạy trên host VM: SharedPreferences mock; không Hive; không plugin
// thật (dùng seam playClipTestOverride / speakTestOverride /
// MemorySourceLauncher.openOverride).

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:in4up/screens/memory_mode/controllers/memory_controller.dart';
import 'package:in4up/screens/memory_mode/models/memory_context_audio_logic.dart';
import 'package:in4up/screens/memory_mode/models/review_session.dart';
import 'package:in4up/screens/memory_mode/services/memory_source_launcher.dart';
import 'package:in4up/screens/memory_mode/services/memory_vocab_audio.dart';
import 'package:in4up/screens/memory_mode/widgets/flashcard_presenter.dart'
    show FlashcardPresenter;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ảnh chụp SRS của một từ — so trước/sau khi CHỈ học (không chấm).
({int totalReviews, int stageIndex, DateTime? lastReviewedAt,
    DateTime? nextReviewAt}) _itemSrs(MemoryController c, String word) {
  final item = c.allItems.firstWhere((i) => i.word == word);
  return (
    totalReviews: item.totalReviews,
    stageIndex: item.stage.index,
    lastReviewedAt: item.lastReviewedAt,
    nextReviewAt: item.nextReviewAt,
  );
}

Future<MemoryController> _loadedController({WidgetTester? tester}) async {
  final controller = MemoryController();
  var waited = Duration.zero;
  while (!controller.isLoaded) {
    const delay = Duration(milliseconds: 5);
    waited += delay;
    if (waited > const Duration(seconds: 5)) {
      fail('MemoryController không load xong sau 5s (SharedPreferences treo?)');
    }
    if (tester != null) {
      await tester.runAsync(() => Future<void>.delayed(delay));
    } else {
      await Future<void>.delayed(delay);
    }
  }
  return controller;
}

Widget _presenter(MemoryController controller) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<MemoryController>.value(value: controller),
      ChangeNotifierProvider<VocabularyProvider>(
        create: (_) => VocabularyProvider(),
      ),
    ],
    child: MaterialApp(
      locale: const Locale('vi'),
      supportedLocales: const [Locale('vi')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const Scaffold(body: FlashcardPresenter()),
    ),
  );
}

const _startTestKey = Key('memory-learn-start-test');
const _backToLearnKey = Key('memory-learn-back');
const _gradeLabels = ['Quên', 'Khó', 'Nhớ', 'Dễ'];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  tearDown(() {
    MemoryVocabAudio.playClipTestOverride = null;
    MemoryVocabAudio.speakTestOverride = null;
    MemorySourceLauncher.openOverride = null;
  });

  group('MemoryController — cài đặt «Học trước khi kiểm tra»', () {
    test('mặc định bật; đổi được qua setter và startReview', () async {
      final c = await _loadedController();
      addTearDown(c.dispose);
      expect(c.learnBeforeTest, isTrue,
          reason: 'THƯ-35: bước học là mặc định — thẻ không «thiên kiểm tra»');

      c.setLearnBeforeTest(false);
      expect(c.learnBeforeTest, isFalse);
      c.setLearnBeforeTest(true);
      expect(c.learnBeforeTest, isTrue);

      expect(c.addWord(word: 'cfgword', meaning: ' cấu hình '), isTrue);
      c.startReview(mode: ReviewMode.cram, learnBeforeTest: false);
      expect(c.learnBeforeTest, isFalse);
      c.startReview(mode: ReviewMode.cram, learnBeforeTest: true);
      expect(c.learnBeforeTest, isTrue);
    });

    test('mở phiên + lật thẻ (hành động không phải chấm) ⇒ SRS y nguyên',
        () async {
      final c = await _loadedController();
      addTearDown(c.dispose);
      expect(c.addWord(word: 'silentcard', meaning: 'yên lặng'), isTrue);

      final before = _itemSrs(c, 'silentcard');
      expect(before.totalReviews, 0);
      expect(before.lastReviewedAt, isNull);

      c.startReview(mode: ReviewMode.cram);
      expect(c.isReviewing, isTrue);

      // Học không phải chấm: lật qua lật lại vẫn không ghi gì.
      c.flipCard();
      c.flipCard();

      final after = _itemSrs(c, 'silentcard');
      expect(after.totalReviews, before.totalReviews);
      expect(after.stageIndex, before.stageIndex);
      expect(after.lastReviewedAt, before.lastReviewedAt);
      expect(after.nextReviewAt, before.nextReviewAt);
      expect(c.stats.reviewedToday, 0);
      expect(c.stats.correctToday, 0);
    });
  });

  group('FlashcardPresenter — bước học trước khi kiểm tra', () {
    testWidgets(
        'mở thẻ ⇒ màn hình học (từ + nghĩa + CTA), không nút chấm, không ghi SRS',
        (tester) async {
      final c = await _loadedController(tester: tester);
      expect(c.addWord(word: 'bellword', meaning: 'chuông'), isTrue);
      expect(c.addWord(word: 'secondcard', meaning: 'thứ hai'), isTrue);
      c.startReview(mode: ReviewMode.cram);
      final first = c.currentCard!;
      final before = _itemSrs(c, first.word);

      await tester.pumpWidget(_presenter(c));
      await tester.pump();

      // Bước học: đủ dữ liệu xem + CTA chủ động chuyển sang kiểm tra.
      expect(find.byKey(_startTestKey), findsOneWidget);
      expect(find.text('Chuyển sang kiểm tra'), findsOneWidget);
      expect(find.text(first.word), findsOneWidget);
      expect(find.text(first.meaning!), findsOneWidget);

      // Không có bất kỳ UI chấm điểm nào ở bước học.
      for (final label in _gradeLabels) {
        expect(find.widgetWithText(ElevatedButton, label), findsNothing,
            reason: 'bước học không được nút chấm "$label"');
      }
      expect(find.byKey(_backToLearnKey), findsNothing,
          reason: 'chưa ở giai đoạn kiểm tra thì không có nút quay lại');
      expect(find.text('🤔 Cố nhớ nghĩa rồi tap để lật'), findsNothing);

      // Không ghi SRS chỉ vì mở thẻ để học.
      final after = _itemSrs(c, first.word);
      expect(after.totalReviews, before.totalReviews);
      expect(after.lastReviewedAt, before.lastReviewedAt);
      expect(after.nextReviewAt, before.nextReviewAt);
      expect(c.stats.reviewedToday, 0);
      expect(c.stats.correctToday, 0);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      c.dispose();
    });

    testWidgets('thiếu nghĩa/ví dụ ⇒ fallback «Chưa có …», vẫn học được',
        (tester) async {
      final c = await _loadedController(tester: tester);
      expect(c.addWord(word: 'bareword'), isTrue);
      c.startReview(mode: ReviewMode.cram);

      await tester.pumpWidget(_presenter(c));
      await tester.pump();

      expect(find.text('Chưa có nghĩa'), findsOneWidget);
      expect(find.text('Chưa có ví dụ'), findsOneWidget);
      expect(find.byKey(const Key('memory-learn-play-clip')), findsNothing);
      expect(find.byKey(const Key('memory-learn-open-source')), findsNothing);
      expect(find.byKey(_startTestKey), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      c.dispose();
    });

    testWidgets('nghe (clip seam) ở bước học: phát được, SRS không đổi',
        (tester) async {
      final c = await _loadedController(tester: tester);
      expect(
        c.addWord(
          word: 'heardword',
          meaning: 'đã nghe',
          audioPath: '/audio/lesson.mp3',
          sourceFile: 'Bài giảng',
        ),
        isTrue,
      );
      c.startReview(mode: ReviewMode.cram);

      MemoryResolvedAudioClip? playedClip;
      MemoryVocabAudio.playClipTestOverride = (clip) async {
        playedClip = clip;
        return true;
      };

      await tester.pumpWidget(_presenter(c));
      await tester.pump();

      // Nút nghe câu gốc trên màn hình học (dữ liệu audio có sẵn).
      expect(find.byKey(const Key('memory-learn-play-clip')), findsOneWidget);
      await tester.tap(find.byKey(const Key('memory-learn-play-clip')));
      await tester.pumpAndSettle();
      expect(playedClip, isNotNull);
      expect(playedClip!.audioPath, '/audio/lesson.mp3');

      // Nghe bằng nút loa ở thanh công cụ cũng chỉ phát — không ghi.
      playedClip = null;
      await tester.tap(find.byKey(const Key('memory-review-speak')));
      await tester.pumpAndSettle();
      expect(playedClip, isNotNull,
          reason: 'nút loa phải phát đoạn cắt (không cần chấm mới nghe)');

      final after = _itemSrs(c, 'heardword');
      expect(after.totalReviews, 0, reason: 'nghe không phải chấm');
      expect(after.lastReviewedAt, isNull);
      expect(c.stats.reviewedToday, 0);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      c.dispose();
    });

    testWidgets('không có clip: nút loa dùng TTS seam, vẫn không ghi SRS',
        (tester) async {
      final c = await _loadedController(tester: tester);
      expect(c.addWord(word: 'ttsonly', meaning: 'chỉ TTS'), isTrue);
      c.startReview(mode: ReviewMode.cram);

      final spoken = <String>[];
      MemoryVocabAudio.speakTestOverride = (word, language) async {
        spoken.add('$word@$language');
      };

      await tester.pumpWidget(_presenter(c));
      await tester.pump();

      expect(find.byKey(const Key('memory-learn-play-clip')), findsNothing);
      await tester.tap(find.byKey(const Key('memory-review-speak')));
      await tester.pumpAndSettle();

      expect(spoken, ['ttsonly@auto']);
      expect(c.allItems.single.totalReviews, 0);
      expect(c.allItems.single.lastReviewedAt, isNull);
      expect(c.stats.reviewedToday, 0);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      c.dispose();
    });

    testWidgets('clip lỗi ⇒ fallback TTS qua cùng bộ điều phối audio',
        (tester) async {
      final c = await _loadedController(tester: tester);
      expect(
        c.addWord(
          word: 'fallbacktts',
          meaning: 'dự phòng',
          audioPath: '/audio/missing.mp3',
          audioStart: const Duration(seconds: 1),
          audioEnd: const Duration(seconds: 2),
        ),
        isTrue,
      );
      c.startReview(mode: ReviewMode.cram);

      var clipAttempts = 0;
      final spoken = <String>[];
      MemoryVocabAudio.playClipTestOverride = (clip) async {
        clipAttempts++;
        return false;
      };
      MemoryVocabAudio.speakTestOverride = (word, language) async {
        spoken.add('$word@$language');
      };

      await tester.pumpWidget(_presenter(c));
      await tester.pump();
      final playButton = find.byKey(const Key('memory-learn-play-clip'));
      await tester.ensureVisible(playButton);
      await tester.tap(playButton);
      await tester.pumpAndSettle();

      expect(clipAttempts, 1);
      expect(spoken, ['fallbacktts@auto']);
      expect(c.allItems.single.totalReviews, 0);
      expect(c.stats.reviewedToday, 0);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      c.dispose();
    });

    testWidgets('mở nguồn từ bước học không đổi SRS', (tester) async {
      final c = await _loadedController(tester: tester);
      expect(
        c.addWord(
          word: 'sourceword',
          meaning: 'nguồn',
          audioPath: '/audio/source.mp3',
          sourceFile: 'Bài giảng',
        ),
        isTrue,
      );
      c.startReview(mode: ReviewMode.cram);

      MemorySourceDescriptor? openedSource;
      MemorySourceLauncher.openOverride = (context, descriptor, item) async {
        openedSource = descriptor;
        return true;
      };

      await tester.pumpWidget(_presenter(c));
      await tester.pump();
      final sourceButton = find.byKey(const Key('memory-learn-open-source'));
      await tester.ensureVisible(sourceButton);
      await tester.tap(sourceButton);
      await tester.pumpAndSettle();

      expect(openedSource, isNotNull);
      expect(openedSource!.kind, MemorySourceKind.audioClip);
      expect(openedSource!.sourceRef, '/audio/source.mp3');
      expect(c.allItems.single.totalReviews, 0);
      expect(c.allItems.single.lastReviewedAt, isNull);
      expect(c.stats.reviewedToday, 0);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      c.dispose();
    });

    testWidgets(
        'CTA sang kiểm tra ⇒ đúng UI chấm cũ; chỉ CHẤM THẬT mới ghi SRS; thẻ kế lại ở bước học',
        (tester) async {
      final c = await _loadedController(tester: tester);
      expect(c.addWord(word: 'gradecard', meaning: 'chấm được'), isTrue);
      expect(c.addWord(word: 'nextcard', meaning: 'thẻ kế'), isTrue);
      c.startReview(mode: ReviewMode.cram);
      final first = c.currentCard!;

      await tester.pumpWidget(_presenter(c));
      await tester.pump();

      await tester.tap(find.byKey(_startTestKey));
      await tester.pumpAndSettle();

      // Giai đoạn kiểm tra = đúng UI cũ (PSRC-197): 4 nút hiện khi chưa lật.
      expect(find.byKey(_startTestKey), findsNothing);
      for (final label in _gradeLabels) {
        expect(find.widgetWithText(ElevatedButton, label), findsOneWidget);
      }
      expect(find.byKey(_backToLearnKey), findsOneWidget);
      expect(c.stats.reviewedToday, 0,
          reason: 'chuyển sang kiểm tra chưa phải chấm');

      // Chấm thật ⇒ luồng đánh giá hiện có ghi nhận như trước.
      await tester.tap(find.widgetWithText(ElevatedButton, 'Nhớ'));
      await tester.pumpAndSettle();

      final graded = c.allItems.firstWhere((i) => i.id == first.id);
      expect(graded.totalReviews, greaterThan(0),
          reason: 'chấm thật phải ghi vào lịch ôn');
      expect(graded.lastReviewedAt, isNotNull);
      expect(c.stats.reviewedToday, greaterThan(0));
      expect(c.currentCard, isNotNull);
      expect(c.currentCard!.id, isNot(first.id));

      // Thẻ kế tự quay lại BƯỚC HỌC (mặc định), không vào thẳng kiểm tra.
      expect(find.byKey(_startTestKey), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, 'Nhớ'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      c.dispose();
    });

    testWidgets('quay lại bước học từ kiểm tra + hủy phiên: không ghi gì',
        (tester) async {
      final c = await _loadedController(tester: tester);
      expect(c.addWord(word: 'backcard', meaning: 'quay lại'), isTrue);
      c.startReview(mode: ReviewMode.cram);

      await tester.pumpWidget(_presenter(c));
      await tester.pump();

      await tester.tap(find.byKey(_startTestKey));
      await tester.pumpAndSettle();

      // Đang lật ở giai đoạn kiểm tra…
      c.flipCard();
      await tester.pumpAndSettle();

      // …quay lại bước học phải lật về mặt trước, không ghi SRS.
      await tester.tap(find.byKey(_backToLearnKey));
      await tester.pumpAndSettle();
      expect(find.byKey(_startTestKey), findsOneWidget);
      expect(c.isCardFlipped, isFalse);
      expect(c.stats.reviewedToday, 0);

      // Hủy phiên bằng nút đóng (thoát được) — SRS vẫn y nguyên.
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(c.isReviewing, isFalse);
      expect(c.currentCard, isNull);

      final after = _itemSrs(c, 'backcard');
      expect(after.totalReviews, 0);
      expect(after.lastReviewedAt, isNull);
      expect(c.stats.reviewedToday, 0);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      c.dispose();
    });

    testWidgets('tắt cài đặt ⇒ vào thẳng kiểm tra như hành vi cũ',
        (tester) async {
      final c = await _loadedController(tester: tester);
      expect(c.addWord(word: 'oldway', meaning: 'cách cũ'), isTrue);
      c.setLearnBeforeTest(false);
      c.startReview(mode: ReviewMode.cram);

      await tester.pumpWidget(_presenter(c));
      await tester.pump();

      expect(find.byKey(_startTestKey), findsNothing);
      expect(find.widgetWithText(ElevatedButton, 'Nhớ'), findsOneWidget);

      // Bật lại giữa phiên ⇒ thẻ hiện tại về bước học (quay lại được).
      c.setLearnBeforeTest(true);
      await tester.pump();
      expect(find.byKey(_startTestKey), findsOneWidget);
      expect(find.widgetWithText(ElevatedButton, 'Nhớ'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      c.dispose();
    });

    testWidgets('Cài đặt ôn tập có công tắc «Học trước khi kiểm tra»',
        (tester) async {
      final c = await _loadedController(tester: tester);
      expect(c.addWord(word: 'settingscard', meaning: 'cài đặt'), isTrue);
      c.startReview(mode: ReviewMode.cram);

      await tester.pumpWidget(_presenter(c));
      await tester.pump();

      await tester.tap(find.byKey(const Key('memory-review-settings')));
      await tester.pumpAndSettle();
      expect(find.text('Học trước khi kiểm tra'), findsOneWidget);
      expect(find.text('Chấm điểm khi chưa lật thẻ'), findsOneWidget,
          reason: 'cài đặt cũ của PSRC-197 vẫn còn');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      c.dispose();
    });
  });

  group('i18n — chuỗi mới của THƯ-35 phủ đủ 8 locale (rule #5)', () {
    const strings = [
      'Học trước khi kiểm tra',
      'Chuyển sang kiểm tra',
      'Quay lại bước học',
      'Chưa có ví dụ',
      'Xem nghĩa, nghe phát âm, rồi chủ động chuyển sang kiểm tra.',
    ];
    const locales = ['en', 'hi', 'zh', 'zh_TW', 'si', 'my', 'th', 'ja'];

    test('đủ bản dịch cho en + 4 locale T2 và 3 locale ưu tiên', () {
      for (final locale in locales) {
        for (final text in strings) {
          final translated = AppUITranslations.translate(text, locale);
          expect(translated, isNot(text),
              reason: '$locale chưa có bản dịch cho "$text"');
          expect(translated.trim(), isNotEmpty);
        }
      }
    });

    test('không locale nào rơi về tiếng Việt', () {
      final vietnamese = RegExp(r'[đĐơƠưƯ]|'
          r'[ảạằắẳẵặầấẩẫậ]|[ẻẽẹềếểễệ]|[ỉĩị]|'
          r'[ỏọồốổỗộờớởỡợ]|[ủũụừứửữự]|[ỳỷỹỵ]');
      for (final locale in locales) {
        for (final text in strings) {
          final translated = AppUITranslations.translate(text, locale);
          expect(vietnamese.hasMatch(translated), isFalse,
              reason: '$locale → "$translated"');
        }
      }
    });
  });
}
