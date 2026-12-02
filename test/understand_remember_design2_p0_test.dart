import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/language/app_ui_translations.dart';
import 'package:in4up/core/language/generated_priority_native_pack.dart';
import 'package:in4up/screens/memory_mode/models/garden_row_layout.dart';
import 'package:in4up/screens/memory_mode/models/memory_item.dart';
import 'package:in4up/screens/memory_mode/models/memory_stage.dart';
import 'package:in4up/screens/memory_mode/services/memory_vocab_audio.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PLAN-063 / ADR-0069 — Tab Hiểu (Comprehension Studio) P0', () {
    test('MainShell ẩn ShellMiniPlayer lặp & hiểu thanh 5 điểm chạm tĩnh >= 44pt', () {
      final shell = File('lib/screens/main_shell.dart').readAsStringSync();
      final understand =
          File('lib/screens/understand_mode/understand_mode_screen.dart')
              .readAsStringSync();
      final speedChip =
          File('lib/screens/understand_mode/widgets/speed_chip.dart')
              .readAsStringSync();

      expect(shell, contains('if (_currentTab == _PrimaryTab.understand)'));
      expect(shell, contains('showingUnderstandPlayer'));
      expect(understand, contains('onLineLongPress:'));
      expect(understand, contains('_loopSentenceFromLrcLine'));
      expect(understand, contains("Key('understand-missing-lrc-view')"));
      expect(understand, contains("Key('understand-studio-5slot-bar')"));
      expect(understand, contains("Key('understand-studio-ab-loop')"));
      expect(understand, isNot(contains('Hãy tạo LRC từ Tab Nghe')));
      expect(understand, isNot(contains('scrollDirection: Axis.horizontal')));
      expect(speedChip, contains('BoxConstraints(minWidth: 44, minHeight: 44)'));
    });
  });

  group('PLAN-063 / ADR-0069 — Tab Nhớ (Unified Memory Sanctuary) P0', () {
    test('buildAdaptiveGardenRows O(N) không bao giờ ép thẻ Hạt giống vào ô hẹp khi sort A–Z', () {
      MemoryItem card(String id, MemoryStage stage) => MemoryItem(
            id: id,
            word: id,
            stage: stage,
            createdAt: DateTime(2026, 1, 1),
            nextReviewAt: DateTime(2099, 1, 1),
          );

      final items = [
        card('a-bloom', MemoryStage.bloom),
        card('b-seed', MemoryStage.seed),
        card('c-sprout', MemoryStage.sprout),
        card('d-bloom', MemoryStage.bloom),
      ];

      final rows = buildAdaptiveGardenRows(items);
      expect(rows.length, 3);
      expect(rows[0].map((e) => e.id), ['a-bloom']);
      expect(rows[1].map((e) => e.id), ['b-seed']);
      expect(rows[2].map((e) => e.id), ['c-sprout', 'd-bloom']);
    });

    test('speakOnce phát từng thẻ liên tiếp mà không tắt công tắc Tự đọc toàn cục', () async {
      final spoken = <String>[];
      final audio = MemoryVocabAudio.test(
        readPreference: () async => true,
        writePreference: (_) async {},
        stopPlayback: () async {},
        speakWord: (word) async => spoken.add(word),
      );
      await audio.ensureLoaded();
      await audio.speakOnce('one');
      await audio.speakOnce('two');
      expect(spoken, ['one', 'two']);
      expect(audio.autoRead.value, isTrue);
    });

    test('Sàn cỡ chữ >= 12sp ở giai đoạn Hoa & độ tương phản textOpacity >= 0.88', () {
      final bloomCard = MemoryItem(
        id: '1',
        word: 'tranquility',
        stage: MemoryStage.bloom,
        createdAt: DateTime(2026, 1, 1),
        nextReviewAt: DateTime(2099, 1, 1),
      );
      expect(bloomCard.getFontSize(16), greaterThanOrEqualTo(12.0));
      for (final stage in MemoryStage.values) {
        expect(stage.textOpacity, greaterThanOrEqualTo(0.88));
      }
    });
  });

  group('Quy tắc vàng #5 — độ phủ 8 ngôn ngữ ưu tiên', () {
    const locales = ['en', 'hi', 'zh', 'zh_TW', 'si', 'my', 'th', 'ja'];
    const keys = [
      'Hạt giống',
      'Hoa',
      'Ôn nhanh',
      'Tắt tự đọc từ vựng',
      'Bật tự đọc từ vựng',
      'Đã xóa "{value0}" khỏi vườn',
      'Văn bản chưa có mốc thời gian (LRC)',
      'Đã lặp câu đã chọn',
      'Cách đặt lặp A–B',
    ];

    test('generatedPriorityNativePack dịch đầy đủ không rơi về tiếng Việt', () {
      for (final key in keys) {
        final entry = generatedPriorityNativePack[key];
        expect(entry, isNotNull, reason: 'Thiếu "$key"');
        for (final loc in locales) {
          expect((entry![loc] ?? '').trim().isNotEmpty, isTrue);
        }
      }
      expect(
        AppUITranslations.translate('Đã xóa "harmony" khỏi vườn', 'en'),
        'Removed "harmony" from garden',
      );
    });
  });
}
