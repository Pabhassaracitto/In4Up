// THƯ-52 (TIPI-TAP-WORDLIST-001) — phản hồi HUB trên PR #415, điểm 1:
//
//   `TipitakaWorklistService.saveSelection` gọi `findByWord` +
//   `addWithAutoClassify` không kèm `canonicalText`, mà nhánh đó tra bằng
//   `resolveSurfaceForm(normalized)` **KHÔNG ngôn ngữ** ⇒ từ cùng chữ nhưng
//   khác ngôn ngữ có thể bị gộp vào mục ngôn ngữ khác, sai metadata/nghĩa và
//   báo "đã có" sai.
//
// Tệp này khoá đúng hợp đồng sau khi sửa, với kho TỪ VỰNG THẬT (Hive, cùng
// `VocabularyProvider` mà Wordlist đọc):
//
//   1. Cùng chữ khác ngôn ngữ ⇒ HAI mục riêng, cả hai thứ tự lưu, nghĩa của
//      mục này không rơi sang mục kia, ngữ cảnh/neo không lẫn.
//   2. Cùng chữ cùng ngôn ngữ ⇒ bổ sung ngữ cảnh vào ĐÚNG mục đó, giữ nghĩa
//      người dùng đã nhập, không tạo bản sao.
//   3. Dạng bề mặt đã liên kết (surface form) ⇒ gắn vào từ gốc cùng ngôn ngữ,
//      không tạo mục thứ hai, không ghi đè nghĩa từ gốc.
//   4. Nạp lại Wordlist từ đĩa ⇒ mục, ngôn ngữ, ngữ cảnh và neo còn nguyên;
//      tra theo ngôn ngữ vẫn phân biệt được hai mục cùng chữ.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:in4up/features/tipitaka/models/book.dart';
import 'package:in4up/features/tipitaka/models/segment.dart';
import 'package:in4up/features/tipitaka/services/tipitaka_worklist_service.dart';
import 'package:in4up/models/word_entry.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _book = TipitakaBook(
  id: 1,
  collectionId: 1,
  code: 'DN',
  namePali: 'Dīgha Nikāya',
  nameEn: 'Long Discourses',
  nameVi: 'Trường Bộ Kinh',
  orderIndex: 0,
);

const _paliText = 'Evaṁ me sutaṁ: dhammaṁ deseti.';
const _viText = 'Tôi nghe như vầy: Ngài thuyết pháp.';

const _segment = TipitakaSegment(
  id: 7,
  bookId: 1,
  reference: 'DN 1.1',
  paragraphNo: 3,
  paliText: _paliText,
  translationVi: _viText,
  orderIndex: 0,
);

TipitakaWorklistService _service() => TipitakaWorklistService(
      sourceIdentityLoader: () async => 'tipitaka:test-db',
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late VocabularyProvider provider;

  setUpAll(() async {
    tempDir = Directory.systemTemp.createTempSync('in4up_tipi_lang_save_');
    Hive.init(tempDir.path);
    await VocabularyProvider.ensureBoxOpen();
    final settings = await Hive.openBox('settings');
    // Không để bước lưu từ tự chạy resolve IPA (mạng/plugin) trong test.
    await settings.put('ipa_save_source', 'off');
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
  });

  tearDown(() async {
    await provider.flushPendingWordSaves();
    await provider.clearAllData();
  });

  /// Lưu một từ vào Wordlist đúng như reader gọi (ngôn ngữ do phía gọi khai).
  Future<TipitakaWorklistSaveResult> save(
    String word, {
    required String language,
    int startOffset = 15,
    String sourceText = '',
  }) =>
      _service().saveSelection(
        vocabulary: provider,
        book: _book,
        segment: _segment,
        selectedText: word,
        startOffset: startOffset,
        endOffset: startOffset + word.length,
        selectionLanguage: language,
        sourceText: sourceText.isEmpty
            ? (language == 'pi' ? _paliText : _viText)
            : sourceText,
      );

  WordEntry entryOf(String id) {
    final entry = provider.findById(id);
    expect(entry, isNotNull, reason: 'mục $id phải còn trong Wordlist');
    return entry!;
  }

  group('cùng chữ khác ngôn ngữ — KHÔNG gộp mục', () {
    test('Pāḷi lưu trước, tiếng Anh lưu sau: hai mục riêng, nghĩa không lẫn',
        () async {
      // Người dùng lưu `dhamma` từ câu Pāḷi rồi tự nhập nghĩa tiếng Việt.
      final pali = await save('dhamma', language: 'pi');
      provider.updateWord(pali.wordId, meaning: 'pháp');
      await provider.flushPendingWordSaves();

      final english = await save(
        'dhamma',
        language: 'en',
        sourceText: 'The Dhamma is well expounded by the Blessed One.',
      );

      expect(english.wordId, isNot(pali.wordId),
          reason: 'cùng chữ nhưng khác ngôn ngữ phải là hai mục');
      expect(english.wasExisting, isFalse,
          reason: 'mục Pāḷi không được báo là "đã có" cho từ tiếng Anh');

      final paliEntry = entryOf(pali.wordId);
      final englishEntry = entryOf(english.wordId);
      expect(paliEntry.language, 'pi');
      expect(paliEntry.languages, contains('pi'));
      expect(paliEntry.languages, isNot(contains('en')),
          reason: 'mục Pāḷi không được gắn cờ ngôn ngữ Anh');
      expect(paliEntry.meaning, 'pháp',
          reason: 'nghĩa người dùng nhập phải giữ nguyên');

      expect(englishEntry.language, 'en');
      expect(englishEntry.languages, contains('en'));
      expect(englishEntry.languages, isNot(contains('pi')));
      expect(englishEntry.meaning.trim(), isEmpty,
          reason: 'nghĩa của mục Pāḷi không được rơi sang mục tiếng Anh');

      // Ngữ cảnh và neo đi theo đúng mục, không lẫn.
      expect(paliEntry.contexts, hasLength(1));
      expect(paliEntry.contexts.single.surroundingText, _paliText);
      expect(englishEntry.contexts, hasLength(1));
      expect(englishEntry.contexts.single.surroundingText,
          'The Dhamma is well expounded by the Blessed One.');
      expect(paliEntry.contexts.single.id,
          isNot(englishEntry.contexts.single.id));
    });

    test('tiếng Anh lưu trước, Pāḷi lưu sau — thứ tự ngược vẫn hai mục',
        () async {
      final english = await save('dhamma', language: 'en');
      expect(english.wasExisting, isFalse);

      final pali = await save('dhamma', language: 'pi');
      expect(pali.wordId, isNot(english.wordId));
      expect(pali.wasExisting, isFalse,
          reason: 'mục tiếng Anh không được báo là "đã có" cho từ Pāḷi');
      expect(entryOf(pali.wordId).language, 'pi');
      expect(entryOf(english.wordId).language, 'en');
    });

    test('tiếng Việt trùng chữ với mục tiếng Anh có sẵn (dữ liệu cũ) — tách',
        () async {
      // Mục cũ khai ngôn ngữ Anh nhưng chữ là tiếng Việt: KHÔNG được lấy nó
      // làm "đã có" cho từ tiếng Việt, và tuyệt đối không xoá nó.
      final legacy = provider.addWithAutoClassify(
        text: 'nhà',
        language: 'en',
        meaning: 'house',
      );
      await provider.flushPendingWordSaves();

      final vietnamese = await save('nhà', language: 'vi');

      expect(vietnamese.wasExisting, isFalse);
      expect(vietnamese.wordId, isNot(legacy.id));
      expect(provider.findById(legacy.id), isNotNull,
          reason: 'không được tự xóa mục cũ');
      expect(provider.findById(legacy.id)!.meaning, 'house');
      expect(entryOf(vietnamese.wordId).language, 'vi');
      expect(provider.resolveSurfaceForm('nhà', language: 'en')!.id, legacy.id);
      expect(provider.resolveSurfaceForm('nhà', language: 'vi')!.id,
          vietnamese.wordId);
    });
  });

  group('cùng chữ cùng ngôn ngữ — bổ sung, không ghi đè, không nhân bản',
      () {
    test('lưu lần hai vào đúng mục cũ, giữ nghĩa, thêm ngữ cảnh mới', () async {
      final first = await save('dhamma', language: 'pi');
      provider.updateWord(first.wordId, meaning: 'pháp (nghĩa người dùng)');
      await provider.flushPendingWordSaves();

      // Lượt hai ở VỊ TRÍ KHÁC trong cùng đoạn (chạm lại đúng từ đó).
      final second = await save('dhamma', language: 'pi', startOffset: 15 + 2);
      await provider.flushPendingWordSaves();

      expect(second.wordId, first.wordId, reason: 'phải gộp vào đúng mục cũ');
      expect(second.wasExisting, isTrue);
      expect(provider.allWords.where((w) => w.word == 'dhamma'), hasLength(1),
          reason: 'không được tạo bản sao cùng ngôn ngữ');

      final entry = entryOf(first.wordId);
      expect(entry.meaning, 'pháp (nghĩa người dùng)',
          reason: 'lượt lưu thứ hai không được ghi đè nghĩa đã nhập');
      // Hai vị trí chạm khác nhau ⇒ hai NEO; ngữ cảnh cùng đoạn + cùng ngôn
      // ngữ thì gộp làm một (hợp đồng của `addTipitakaContext`).
      expect(entry.tipitakaAnchors, hasLength(2));
      expect(entry.tipitakaContexts, hasLength(1),
          reason: 'cùng đoạn + cùng ngôn ngữ ⇒ một ngữ cảnh, không nhân bản');
      expect(entry.tipitakaContexts.single.selectionLanguage, 'pi');
      expect(entry.contexts, hasLength(2),
          reason: 'hai lần gặp ở hai vị trí là hai ngữ cảnh trong Wordlist');
    });

    test('mã ngôn ngữ viết khác (`VI` / `vi-VN` / `pli`) vẫn là CÙNG ngôn ngữ',
        () async {
      final first = await save('nhà', language: 'vi');
      final second = await save('nhà', language: 'vi-VN');
      expect(second.wordId, first.wordId,
          reason: 'chuẩn hoá `vi-VN` ⇒ `vi` rồi mới so trùng');
      expect(second.wasExisting, isTrue);
      final entry = entryOf(first.wordId);
      expect(entry.language, 'vi');
      expect(entry.languages, ['vi'],
          reason: 'không nhét thêm mã vùng vào cùng một mục');

      final pali1 = await save('dhamma', language: 'pi');
      final pali2 = await save('dhamma', language: 'pli');
      expect(pali2.wordId, pali1.wordId,
          reason: '`pli` phải quy về `pi` — nếu không sẽ sinh mục trùng');
      expect(entryOf(pali1.wordId).language, 'pi');
    });
  });

  group('dạng bề mặt đã liên kết (linked form)', () {
    test('từ đã là biến thể của một từ gốc cùng ngôn ngữ ⇒ gắn vào gốc',
        () async {
      // `dhammaṁ` đã được liên kết làm dạng bề mặt của gốc `dhamma`.
      final lemma = provider.addWithAutoClassify(
        text: 'dhammaṁ',
        canonicalText: 'dhamma',
        language: 'pi',
        meaning: 'pháp',
      );
      await provider.flushPendingWordSaves();
      expect(lemma.word, 'dhamma');
      expect(lemma.surfaceForms, contains('dhammaṁ'));

      final saved = await save('dhammaṁ', language: 'pi');
      await provider.flushPendingWordSaves();

      expect(saved.wordId, lemma.id,
          reason: 'biến thể cùng ngôn ngữ phải gắn vào từ gốc, không tạo mục mới');
      expect(saved.wasExisting, isTrue);
      expect(provider.allWords, hasLength(1));

      final entry = entryOf(lemma.id);
      expect(entry.word, 'dhamma');
      expect(entry.meaning, 'pháp', reason: 'không ghi đè nghĩa từ gốc');
      expect(entry.surfaceForms, contains('dhammaṁ'));
      expect(entry.contexts, hasLength(1));
      expect(entry.contexts.single.anchorText, 'dhammaṁ');
    });

    test('biến thể của từ gốc NGÔN NGỮ KHÁC không bị gắn nhầm', () async {
      final englishLemma = provider.addWithAutoClassify(
        text: 'paths',
        canonicalText: 'path',
        language: 'en',
        meaning: 'con đường',
      );
      await provider.flushPendingWordSaves();

      final pali = await save('paths', language: 'pi');
      expect(pali.wordId, isNot(englishLemma.id));
      expect(pali.wasExisting, isFalse);
      expect(entryOf(englishLemma.id).meaning, 'con đường');
      expect(provider.findById(englishLemma.id)!.contexts, isEmpty);
    });
  });

  group('nạp lại Wordlist từ đĩa (Hive)', () {
    test('hai mục cùng chữ khác ngôn ngữ sống sót, tra theo ngôn ngữ vẫn tách',
        () async {
      final pali = await save('dhamma', language: 'pi');
      final english = await save('dhamma', language: 'en');
      provider.updateWord(pali.wordId, meaning: 'pháp');
      await provider.flushPendingWordSaves();

      // Đóng và nạp lại y như mở lại app.
      await provider.loadData();

      final loadedPali = entryOf(pali.wordId);
      final loadedEnglish = entryOf(english.wordId);
      expect(loadedPali.language, 'pi');
      expect(loadedPali.meaning, 'pháp');
      expect(loadedPali.contexts, hasLength(1));
      expect(loadedPali.tipitakaAnchors, hasLength(1));
      expect(loadedPali.tipitakaAnchors.single.language, 'pi');

      expect(loadedEnglish.language, 'en');
      expect(loadedEnglish.contexts, hasLength(1));
      expect(loadedEnglish.tipitakaAnchors.single.language, 'en');

      expect(provider.findByWord('dhamma'), isNotNull,
          reason: 'từ vừa lưu phải tìm lại được trong Wordlist');
      expect(provider.resolveSurfaceForm('dhamma', language: 'pi')!.id,
          pali.wordId);
      expect(provider.resolveSurfaceForm('dhamma', language: 'en')!.id,
          english.wordId);
      // Khoá neo khác nhau ⇒ cùng offset vẫn là hai ngữ cảnh riêng.
      expect(loadedPali.tipitakaAnchors.single.language,
          isNot(loadedEnglish.tipitakaAnchors.single.language));
    });
  });
}
