// TPI-LEARN-002 — Đồng bộ đánh giá từ vựng Tipiṭaka ↔ kho chung.
//
// Hợp đồng: reader Tipiṭaka chấm 1 từ ⇒ tab Đọc/wordlist thấy ngay, và từ
// chấm ở tab Đọc hiện màu trong kinh Pāli. Không còn store "đóng hộp".
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:in4up/features/tipitaka/services/tipitaka_word_difficulty_store.dart';
import 'package:in4up/features/tipitaka/models/word_difficulty.dart';
import 'package:in4up/providers/vocabulary_bridge.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late VocabularyProvider provider;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('in4up_tipitaka_sync_test');
    Hive.init(tempDir.path);
  });

  tearDownAll(() async {
    await Hive.deleteFromDisk();
    await Hive.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    provider = VocabularyProvider();
    await provider.loadData();
    VocabularyBridge.init(provider);
  });

  tearDown(() async {
    await provider.clearAllData();
  });

  test('chấm trong Tipiṭaka → entry thật trong kho chung (wordlist/Đọc thấy)',
      () async {
    final store = TipitakaWordDifficultyStore.forTesting();
    await store.ensureLoaded();

    await store.setLevel('dhammā', DifficultyLevel.hard, bookKey: 'bk-dn');

    expect(VocabularyBridge.findByWord('dhammā')?.userDifficulty,
        DifficultyLevel.hard);
    // Đọc ngược qua facade: overlay kho chung thắng.
    expect(store.levelFor('dhammā'), DifficultyLevel.hard);
    // Khoá giữ dấu Pāli — dhammā ≠ dhamma.
    expect(VocabularyBridge.findByWord('dhamma')?.userDifficulty, isNull);
    store.dispose();
  });

  test('chấm ở kho chung (đường tab Đọc) → facade Tipiṭaka thấy ngay',
      () async {
    final store = TipitakaWordDifficultyStore.forTesting();
    await store.ensureLoaded();
    expect(store.levelFor('buddha'), isNull);

    // Cùng đường ghi như TextProvider.markWordDifficulty.
    VocabularyBridge.upsertDifficulty(
      text: normalizeVocabKey('Buddha.'),
      difficulty: DifficultyLevel.easy,
    );
    // Provider notify → listener của facade → overlay rebuild (đồng bộ).
    expect(store.levelFor('buddha'), DifficultyLevel.easy);
    store.dispose();
  });

  test('migration: prefs cũ tipitaka.word_difficulty.v1 vào kho chung 1 lần',
      () async {
    SharedPreferences.setMockInitialValues({
      'tipitaka.word_difficulty.v1': jsonEncode({'sutta': 'easy'}),
      'tipitaka.word_difficulty.books.v1':
          jsonEncode({'a': ['sutta']}),
    });
    final store = TipitakaWordDifficultyStore.forTesting();
    await store.ensureLoaded();
    // Bridge đã sẵn sàng (init ở setUp) ⇒ attach + migration chạy ngay.
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(VocabularyBridge.findByWord('sutta')?.userDifficulty,
        DifficultyLevel.easy);
    // Provenance theo sách vẫn còn (rail thư viện).
    expect(store.profileForBook('a'), {DifficultyLevel.easy: 1});
    // Cờ migration đã ghi — không đẩy lại lần sau.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('tipitaka.word_difficulty.migrated.v1'), isTrue);
    store.dispose();
  });

  test('migration không đè mức người dùng đã chấm ở tab Đọc', () async {
    VocabularyBridge.upsertDifficulty(
      text: 'dhamma',
      difficulty: DifficultyLevel.hard,
    );
    SharedPreferences.setMockInitialValues({
      'tipitaka.word_difficulty.v1': jsonEncode({'dhamma': 'easy'}),
    });
    final store = TipitakaWordDifficultyStore.forTesting();
    await store.ensureLoaded();
    await Future<void>.delayed(const Duration(milliseconds: 20));

    // Kho chung (đã hard từ trước) thắng bản legacy (easy).
    expect(store.levelFor('dhamma'), DifficultyLevel.hard);
    expect(VocabularyBridge.findByWord('dhamma')?.userDifficulty,
        DifficultyLevel.hard);
    store.dispose();
  });

  test('removeLevel xoá ở cả legacy lẫn kho chung', () async {
    final store = TipitakaWordDifficultyStore.forTesting();
    await store.ensureLoaded();
    await store.setLevel('metta', DifficultyLevel.medium);
    expect(VocabularyBridge.findByWord('metta')?.userDifficulty,
        DifficultyLevel.medium);

    await store.removeLevel('metta');
    expect(store.levelFor('metta'), isNull);
    expect(VocabularyBridge.findByWord('metta')?.userDifficulty, isNull);
    store.dispose();
  });

  test('wordlist lọc được theo độ khó chấm từ Tipiṭaka (TPI-LEARN-002 F2)',
      () async {
    final store = TipitakaWordDifficultyStore.forTesting();
    await store.ensureLoaded();
    await store.setLevel('dhammā', DifficultyLevel.hard);
    await store.setLevel('metta', DifficultyLevel.easy);

    provider.setFilterDifficulty(DifficultyLevel.hard);
    expect(provider.filterDifficulty, DifficultyLevel.hard);
    final hardOnly = provider.displayedWords;
    expect(hardOnly, isNotEmpty);
    expect(
      hardOnly.every((w) => w.userDifficulty == DifficultyLevel.hard),
      isTrue,
    );
    expect(hardOnly.map((w) => w.word), contains('dhammā'));

    // Gọi lại cùng mức ⇒ tắt lọc (toggle như các filter khác).
    provider.setFilterDifficulty(DifficultyLevel.hard);
    expect(provider.filterDifficulty, isNull);
    expect(provider.displayedWords.length, greaterThanOrEqualTo(2));

    provider.clearAllFilters();
    expect(provider.filterDifficulty, isNull);
    store.dispose();
  });
}
