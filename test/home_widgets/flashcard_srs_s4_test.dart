// test/home_widgets/flashcard_srs_s4_test.dart — PLAN-065 Phase 4 · lát S4
//
// Khoá hai nhóm bất biến cho widget «Thẻ SRS» (FlashcardSrsWidgetProvider):
//
//   A. Snapshot/đồng bộ sau duyệt: thẻ đến hạn thật đi vào `srs.deck`; khi
//      người dùng chấm (later/mastered) trên widget, Flutter áp kết quả lên
//      WordEntry rồi dựng lại snapshot ⇒ deck mất đúng thẻ đó, số đến hạn
//      giảm đúng 1, và ba điểm kỹ năng (Hiểu/Nghe/Đọc) vẫn tách biệt — trục
//      Nghe không bị chạm (Quy tắc vàng #2).
//      Ghi chú phạm vi: test này chạy lớp thuần (dựng snapshot từ danh sách
//      WordEntry), không dựng HomeWidgetSyncCoordinator (cần BuildContext +
//      plugin). Đường debounce/channel thật chỉ xác nhận được trên máy/CI.
//
//   B. Đăng ký Android (khuôn test/files/incoming_file_open_test.dart):
//      receiver FlashcardSrsWidgetProvider có đủ 7 action khớp hằng Kotlin,
//      exported=true, trỏ đúng layout info; kích thước 4×2 ô / minWidth 250dp.
//
// Không có màu, chuỗi UI hay màn hình mới ⇒ không cần i18n/design_lint riêng.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/home_widgets/models/widget_snapshot.dart';
import 'package:in4up/features/home_widgets/services/widget_snapshot_builder.dart';
import 'package:in4up/models/learning_activity.dart';
import 'package:in4up/models/skill_review_data.dart';
import 'package:in4up/models/word_entry.dart';
import 'package:in4up/providers/vocabulary_provider.dart';

final DateTime _now = DateTime.now();

LearningStreakSnapshot _emptyStreak() => LearningStreakSnapshot(
      today: LearningDayActivity.empty('2027-01-02'),
      streak: 0,
      recentDays: const <LearningDayActivity>[],
      activeToday: false,
    );

/// Thẻ có trục Hiểu đã đến hạn, hai trục Nghe/Đọc còn trong tương lai.
WordEntry _dueCard(String id, {double understand = 0.3}) => WordEntry(
      id: id,
      word: 'word_$id',
      meaning: 'nghĩa $id',
      understandData: SkillReviewData(
        score: understand,
        interval: 1,
        repetitions: 1,
        nextReview: _now.subtract(const Duration(days: 1)),
      ),
      listenData: SkillReviewData(
        score: 0.6,
        interval: 6,
        repetitions: 2,
        nextReview: _now.add(const Duration(days: 3)),
      ),
      readData: SkillReviewData(
        score: 0.9,
        interval: 10,
        repetitions: 3,
        nextReview: _now.add(const Duration(days: 5)),
      ),
    );

/// Mô phỏng đúng đường `_reconcile`/`syncNow`: deck = các thẻ `isDue`.
WidgetSnapshot _snapshotOf(List<WordEntry> words) {
  final due = words.where((w) => w.isDue).toList(growable: false);
  return WidgetSnapshotBuilder.build(
    localeCode: 'en',
    streakSnapshot: _emptyStreak(),
    dueWords: due,
    fallbackWords: words,
    isAndroid: true,
    nowEpochMs: 1767312000000,
  );
}

List<String> _deckIds(WidgetSnapshot s) =>
    s.srs.deck.map((c) => c.id).toList(growable: false);

void main() {
  group('PLAN-065 S4 — snapshot thẻ đến hạn & đồng bộ sau duyệt', () {
    test('thẻ đến hạn thật đi vào deck với đủ ba điểm kỹ năng tách biệt', () {
      final words = [_dueCard('a', understand: 0.3), _dueCard('b')];
      final snap = _snapshotOf(words);

      expect(snap.srs.dueVocabCount, 2);
      expect(_deckIds(snap), containsAll(<String>['a', 'b']));

      final card = snap.srs.deck.firstWhere((c) => c.id == 'a');
      expect(card.understandScore, closeTo(0.3, 1e-9));
      expect(card.listenScore, closeTo(0.6, 1e-9));
      expect(card.readScore, closeTo(0.9, 1e-9));
      // Ba trục phải còn là ba nấc riêng, không bị gộp trung bình.
      expect(card.understandDots, isNot(equals(card.readDots)));
    });

    test('chấm «Đã thuộc» trên widget ⇒ thẻ biến mất, số đến hạn giảm đúng 1', () {
      final words = [_dueCard('a'), _dueCard('b')];
      final before = _snapshotOf(words);
      expect(_deckIds(before), contains('a'));

      final ok = VocabularyProvider.applyWidgetOutcomeToEntry(
        words.first,
        outcome: 'mastered',
        actedAt: _now,
      );
      expect(ok, isTrue);
      expect(words.first.isRetiredFromWidget, isTrue);

      final after = _snapshotOf(words);
      expect(_deckIds(after), isNot(contains('a')));
      expect(_deckIds(after), contains('b'));
      expect(after.srs.dueVocabCount, before.srs.dueVocabCount - 1);
    });

    test('chấm «Để sau» ⇒ lịch ôn đẩy sang tương lai, thẻ rời deck', () {
      final words = [_dueCard('a'), _dueCard('b')];
      expect(_deckIds(_snapshotOf(words)), contains('a'));

      VocabularyProvider.applyWidgetOutcomeToEntry(
        words.first,
        outcome: 'later',
        actedAt: _now,
      );

      expect(words.first.understandData.isDue, isFalse);
      final after = _snapshotOf(words);
      expect(_deckIds(after), isNot(contains('a')));
      expect(after.srs.dueVocabCount, 1);
    });

    test('chấm trên widget KHÔNG chạm trục Nghe (Quy tắc vàng #2)', () {
      final card = _dueCard('a');
      final listenBefore = card.listenData.score;
      final listenNextBefore = card.listenData.nextReview;

      VocabularyProvider.applyWidgetOutcomeToEntry(
        card,
        outcome: 'later',
        actedAt: _now,
      );

      expect(card.listenData.score, listenBefore);
      expect(card.listenData.nextReview, listenNextBefore);
    });

    test('snapshot trước/sau khác nhau về deck nhưng cùng schema và ngân sách', () {
      final words = [_dueCard('a'), _dueCard('b'), _dueCard('c')];
      final before = _snapshotOf(words);
      VocabularyProvider.applyWidgetOutcomeToEntry(
        words[1],
        outcome: 'mastered',
        actedAt: _now,
      );
      final after = _snapshotOf(words);

      expect(before.schemaVersion, after.schemaVersion);
      expect(_deckIds(before), isNot(equals(_deckIds(after))));
      final bytes = utf8.encode(after.toEncodedJson()).length;
      expect(bytes, lessThanOrEqualTo(WidgetSnapshot.maxEncodedBytes));
    });
  });

  group('PLAN-065 S4 — đăng ký AppWidget FlashcardSrsWidgetProvider', () {
    const receiverName = 'com.in4up.widgets.FlashcardSrsWidgetProvider';
    const expectedActions = <String>[
      'android.appwidget.action.APPWIDGET_UPDATE',
      'com.in4up.widgets.ACTION_FLIP_CARD',
      'com.in4up.widgets.ACTION_NEXT_CARD',
      'com.in4up.widgets.ACTION_GRADE_AGAIN',
      'com.in4up.widgets.ACTION_GRADE_LATER',
      'com.in4up.widgets.ACTION_GRADE_MASTERED',
      'com.in4up.widgets.ACTION_UNDO_GRADE',
    ];

    String receiverBlock() {
      final manifest =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      final start = manifest.indexOf('android:name="$receiverName"');
      expect(start, greaterThan(0), reason: 'Thiếu receiver $receiverName');
      final receiverOpen = manifest.lastIndexOf('<receiver', start);
      final end = manifest.indexOf('</receiver>', start);
      return manifest.substring(receiverOpen, end);
    }

    test('receiver được khai báo exported, đủ 7 action và trỏ đúng info xml', () {
      final block = receiverBlock();
      expect(block, contains('android:exported="true"'));
      for (final action in expectedActions) {
        expect(block, contains('android:name="$action"'), reason: action);
      }
      expect(
        block,
        contains('@xml/widget_flashcard_srs_info'),
        reason: 'meta-data phải trỏ đúng cấu hình widget',
      );
    });

    test('hằng action trong Kotlin khớp tuyệt đối với Manifest', () {
      final kt = File(
        'android/app/src/main/kotlin/com/in4up/widgets/FlashcardSrsWidgetProvider.kt',
      ).readAsStringSync();
      final block = receiverBlock();
      for (final action in expectedActions.skip(1)) {
        expect(kt, contains('"$action"'), reason: 'Kotlin thiếu $action');
        expect(block, contains(action));
      }
    });

    test('kích thước khớp khổ 4×2 ô và minWidth 250dp', () {
      final info = File(
        'android/app/src/main/res/xml/widget_flashcard_srs_info.xml',
      ).readAsStringSync();
      expect(info, contains('android:targetCellWidth="4"'));
      expect(info, contains('android:targetCellHeight="2"'));
      expect(info, contains('android:minWidth="250dp"'));
      expect(info, contains('android:minResizeWidth="250dp"'));
      expect(info, contains('android:widgetCategory="home_screen"'));
    });
  });
}
