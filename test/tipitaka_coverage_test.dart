// test/tipitaka_coverage_test.dart
//
// TPI-LEARN-002 F5 — độ phủ từ vựng + ôn từ khó + read-along settings (P2):
//   * tipitakaContentTokens tách/đúng khoá store, giữ dấu Pāli;
//   * computeTipitakaCoverage đếm lượt xuất hiện, percent/band đúng ngưỡng;
//   * orderDifficultWordsFirst đọc khó → dễ (giống tab Đọc), hoà theo A–Z;
//   * appearance persist read-along (passes/gap/repeats) + clamp + reset;
//   * wiring UI trong reader/library (source pins).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/tipitaka/models/reader_appearance.dart';
import 'package:in4up/features/tipitaka/services/tipitaka_coverage.dart';
import 'package:in4up_core/vocab_level_difficulty.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('tipitakaContentTokens', () {
    test('tách theo khoảng trắng, giữ dấu Pāli, bỏ dấu câu bám từ', () {
      expect(
        tipitakaContentTokens('Evaṃ me sutaṃ. Dhammā, satthā!'),
        ['evaṃ', 'me', 'sutaṃ', 'dhammā', 'satthā'],
      );
    });

    test('bỏ token 1 ký tự và chuỗi rỗng', () {
      expect(tipitakaContentTokens('a  b   cc'), ['cc']);
      expect(tipitakaContentTokens(''), isEmpty);
      expect(tipitakaContentTokens('   \n\t '), isEmpty);
    });

    test('giữ trùng lặp — độ phủ tính theo lượt xuất hiện', () {
      expect(
        tipitakaContentTokens('dhammā dhammā satthā'),
        ['dhammā', 'dhammā', 'satthā'],
      );
    });
  });

  group('computeTipitakaCoverage', () {
    TipitakaCoverage coverage(List<String> tokens, Set<String> known) =>
        computeTipitakaCoverage(tokens: tokens, isKnown: known.contains);

    test('đếm đúng lượt đã biết / tổng', () {
      final c = coverage(['dhammā', 'satthā', 'dhammā'], {'dhammā'});
      expect(c.known, 2);
      expect(c.tokens, 3);
      expect(c.percent, 67);
    });

    test('band: ≥95 easy, ≥85 fair, còn lại hard, rỗng unknown', () {
      List<String> tokens(int known, int total) => [
            for (var i = 0; i < known; i++) 'dhammā',
            for (var i = known; i < total; i++) 'satthā',
          ];
      expect(coverage(tokens(19, 20), {'dhammā'}).band,
          TipitakaCoverageBand.easy);
      expect(coverage(tokens(9, 10), {'dhammā'}).band,
          TipitakaCoverageBand.fair);
      expect(coverage(tokens(1, 2), {'dhammā'}).band,
          TipitakaCoverageBand.hard);
      expect(coverage([], {'dhammā'}).band, TipitakaCoverageBand.unknown);
      expect(coverage([], {'dhammā'}).percent, 0);
    });
  });

  group('orderDifficultWordsFirst', () {
    test('khó → dễ (veryHard trước easy)', () {
      final order = orderDifficultWordsFirst({
        'dễ': DifficultyLevel.easy,
        'khó': DifficultyLevel.hard,
        'rất': DifficultyLevel.veryHard,
        'tb': DifficultyLevel.medium,
      });
      expect(order, ['rất', 'khó', 'tb', 'dễ']);
    });

    test('hoà mức thì theo bảng chữ cái (ổn định)', () {
      final order = orderDifficultWordsFirst({
        'satthā': DifficultyLevel.hard,
        'dhammā': DifficultyLevel.hard,
      });
      expect(order, ['dhammā', 'satthā']);
    });

    test('rỗng → rỗng', () {
      expect(orderDifficultWordsFirst({}), isEmpty);
    });
  });

  group('TipitakaReaderAppearance — read-along persist', () {
    // LƯU Ý: `instance` là singleton có cờ `_loaded` — test đọc prefs phải
    // chạy TRƯỚC mọi ensureLoaded khác trong file (mỗi file = 1 isolate).

    test('prefs ngoài biên clamp về mặc định an toàn', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'tipitaka.reader.read_aloud_passes': 99,
        'tipitaka.reader.read_aloud_gap_ms': -50,
        'tipitaka.reader.read_aloud_repeats': 0,
      });
      final appearance = TipitakaReaderAppearance.instance;
      await appearance.ensureLoaded();
      expect(appearance.readAloudPasses,
          TipitakaReaderAppearance.maxReadAloudPasses);
      expect(appearance.readAloudGapMs,
          TipitakaReaderAppearance.minReadAloudGapMs);
      expect(appearance.readAloudRepeats,
          TipitakaReaderAppearance.minReadAloudRepeats);
    });

    test('set read-along persist cùng key và notify', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final appearance = TipitakaReaderAppearance.instance;
      await appearance.ensureLoaded();
      var notified = 0;
      appearance.addListener(() => notified++);
      appearance.readAloudPasses = 3;
      appearance.readAloudGapMs = 1200;
      appearance.readAloudRepeats = 2;
      expect(appearance.readAloudPasses, 3);
      expect(appearance.readAloudGapMs, 1200);
      expect(appearance.readAloudRepeats, 2);
      expect(notified, 3);
      // _persist là async — đợi để setInt chạy.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('tipitaka.reader.read_aloud_passes'), 3);
      expect(prefs.getInt('tipitaka.reader.read_aloud_gap_ms'), 1200);
      expect(prefs.getInt('tipitaka.reader.read_aloud_repeats'), 2);
    });

    test('reset() trả về mặc định read-along', () async {
      final appearance = TipitakaReaderAppearance.instance;
      await appearance.ensureLoaded();
      appearance.readAloudPasses = 5;
      appearance.readAloudGapMs = 3000;
      appearance.readAloudRepeats = 5;
      appearance.reset();
      expect(appearance.readAloudPasses, 1);
      expect(appearance.readAloudGapMs, 500);
      expect(appearance.readAloudRepeats, 1);
    });

    // TPI-LEARN-002 F6 — karaoke từng từ mặc định TẮT (đọc trọn câu, TTS mượt).
    test('karaokeWordByWord mặc định tắt, toggle + persist + reset', () async {
      final appearance = TipitakaReaderAppearance.instance;
      await appearance.ensureLoaded();
      expect(appearance.karaokeWordByWord, isFalse);
      var notified = 0;
      appearance.addListener(() => notified++);
      appearance.karaokeWordByWord = true;
      expect(appearance.karaokeWordByWord, isTrue);
      expect(notified, 1);
      // _persist là async — đợi để setBool chạy.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(
        (await SharedPreferences.getInstance())
            .getBool('tipitaka.reader.karaoke_word_by_word'),
        isTrue,
      );
      appearance.reset();
      expect(appearance.karaokeWordByWord, isFalse);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(
        (await SharedPreferences.getInstance())
            .getBool('tipitaka.reader.karaoke_word_by_word'),
        isFalse,
      );
    });
  });

  group('reader/library wiring (source pins)', () {
    late String reader;
    late String appearance;
    late String store;
    late String library;
    late String coverageWidget;

    setUp(() {
      reader = File('lib/features/tipitaka/screens/reader_screen.dart')
          .readAsStringSync();
      appearance =
          File('lib/features/tipitaka/models/reader_appearance.dart')
              .readAsStringSync();
      store = File(
              'lib/features/tipitaka/services/tipitaka_word_difficulty_store.dart')
          .readAsStringSync();
      library = File('lib/features/tipitaka/screens/library_screen.dart')
          .readAsStringSync();
      coverageWidget =
          File('lib/features/tipitaka/widgets/tipitaka_book_coverage.dart')
              .readAsStringSync();
    });

    test('reader header có hàng độ phủ + nút ôn từ khó', () {
      expect(reader, contains("uiText('Độ phủ từ đã biết')"));
      expect(reader, contains("uiText('Ôn từ khó của sách này')"));
      expect(reader, contains('_toggleVocabReview'));
      expect(reader, contains('_refreshCoverage()'));
    });

    test('ôn từ khó đọc khó → dễ với repeatCount/ttsSpeed theo mức', () {
      expect(reader, contains('orderDifficultWordsFirst(ratings)'));
      expect(reader, contains('level.repeatCount'));
      expect(reader, contains('level.ttsSpeed'));
      expect(reader, contains('preparePaliForTts(word)'));
    });

    test('read-along: sheet có 3 slider, article TTS dùng passes/gap', () {
      expect(reader, contains("uiText('Số lượt đọc lại cả bài')"));
      expect(reader, contains("uiText('Số lần lặp mỗi đoạn')"));
      expect(reader, contains("uiText('Khoảng nghỉ giữa các đoạn')"));
      expect(reader, contains('_appearance.readAloudPasses'));
      expect(reader, contains('_appearance.readAloudGapMs'));
      expect(reader, contains('_appearance.readAloudRepeats'));
    });

    // TPI-LEARN-002 F6 — karaoke mặc định TẮT: TTS đọc trọn chunk (mượt),
    // chỉ bật highlight từng từ khi user chọn trong sheet cài đặt.
    test('F6: karaoke mặc định tắt — đọc trọn chunk, toggle trong sheet', () {
      expect(reader, contains("uiText('Hiện karaoke từng từ')"));
      expect(reader,
          contains('Tắt (mặc định): đọc trọn câu, TTS mượt, chỉ tô nền đoạn đang đọc.'));
      expect(reader, contains('_appearance.karaokeWordByWord'));
      expect(reader, contains('final wordByWord = _appearance.karaokeWordByWord;'));
      // Mặc định đọc TRỌN chunk (không chia cụm) ⇒ TTS trơn tru.
      expect(reader, contains('await _tts.speak(chunk.text,'));
      // Cài đặt: key + getter + persist trong appearance.
      expect(appearance, contains("'tipitaka.reader.karaoke_word_by_word'"));
      expect(appearance,
          contains('prefs.setBool(_kKaraokeWordByWord, _karaokeWordByWord)'));
      expect(appearance, contains('bool get karaokeWordByWord'));
    });

    // TPI-LEARN-002 F7 — chấm từ mọi ngôn ngữ: nối onRateWord cho bản dịch/
    // English + truyền ngôn ngữ thực vào setLevel (không ép 'pi').
    test('F7: chấm từ mọi ngôn ngữ — nối onRateWord + truyền language', () {
      expect(reader, contains("language: translation.language ?? primaryLanguage"));
      expect(reader, contains("language: 'en'"));
      expect(reader, contains("language: 'pi'"));
      // Cả 3 khối (Pāli/bản dịch/EN) đều nối onRateWord.
      final onRateCount =
          'onRateWord: onRateWord'.allMatches(reader).length;
      expect(onRateCount, greaterThanOrEqualTo(3));
      // Sheet truyền ngôn ngữ đã chọn vào setLevel.
      expect(reader, contains('language: selectedLang'));
      expect(reader, contains("uiText('Ngôn ngữ')"));
      // onRateWord mang theo (word, language).
      expect(reader, contains('onRateWord!(token, language)'));
    });

    // TPI-LEARN-002 F8 — (a) màu độ khó cho MỌI ngôn ngữ: wordStore +
    // fadeKnownWords nối cả 3 khối (Pāli/bản dịch/EN) nên từ đã chấm ở tab
    // Đọc/wordlist hiện màu trong reader và chạm để chấm tại chỗ; (b) TTS
    // barrier — speak() trả về khi âm mới bắt đầu (play() bất đồng bộ) nên
    // phải chờ xong rồi mới lệnh kế, nếu không "chưa đọc hết đoạn đã nhảy
    // sang câu khác".
    test('F8: wordStore cả 3 khối + TTS barrier sau mỗi speak', () {
      // Đúng 3 khối _TextBlock trong _SectionBlock nhận wordStore.
      expect('wordStore: wordStore,'.allMatches(reader).length, 3);
      // fadeKnownWords tới cả bản dịch/EN (3 khối + renderer _WordDifficulty).
      expect('fadeKnownWords: fadeKnownWords,'.allMatches(reader).length,
          greaterThanOrEqualTo(4));
      // Barrier ở vòng chunk (F9 (#21) gộp karaoke + đọc trọn chunk vào
      // CÙNG một lệnh speak và một barrier — F9.1: barrier nằm trong
      // Future.any với mốc tiến trình) và ở vòng ôn từ khó.
      expect('_tts.awaitLineFinished()'.allMatches(reader).length,
          greaterThanOrEqualTo(2));
      // Barrier công khai trên TtsService (reader không gọi hàm private).
      final tts = File('lib/features/tts/tts_service.dart').readAsStringSync();
      expect(tts, contains('Future<void> awaitLineFinished()'));
      // Copy cài đặt nói rõ mọi ngôn ngữ (không còn "Pāli-only").
      expect(reader, contains("uiText('Hiện màu độ khó mọi ngôn ngữ')"));
      expect(
        reader,
        contains(
          "uiText('Nhấn vào một từ (Pāli/bản dịch/English) để đánh giá — đồng bộ tab Đọc và wordlist.')",
        ),
      );
      // Catalog i18n có key mới (rule #5: en/hi/zh/zh_TW/si).
      final overrides = File('lib/core/language/priority_ui_overrides.dart')
          .readAsStringSync();
      expect(
        overrides,
        contains("'Hiện màu độ khó mọi ngôn ngữ':"),
      );
      expect(
        overrides,
        contains(
          "'Nhấn vào một từ (Pāli/bản dịch/English) để đánh giá — đồng bộ tab Đọc và wordlist.':",
        ),
      );
    });

    // TPI-LEARN-002 F9 (#23) — chọn NHIỀU từ để chấm (cụm danh từ, idioms,
    // từ nhiều âm tiết): long-press đặt neo → chạm mở rộng dải → hàng xác
    // nhận gộp token thành phrase-key (đồng bộ tab Đọc/wordlist); sheet chọn
    // vùng (không study mode) cũng chấm được.
    test('F9 (#23): chọn cụm nhiều từ — long-press → range → chấm phrase', () {
      // State selection sống trong reader (sống qua rebuild từng khối).
      expect(reader, contains('_PhraseSelection? _phraseSel;'));
      expect(
        reader,
        contains(
          'void _phraseLongPress(int segmentId, String language, int tokenIndex)',
        ),
      );
      expect(
        reader,
        contains(
          'phraseSelection: _appearance.wordDifficultyEnabled ? _phraseSel : null',
        ),
      );
      // Chỉ khối khớp segment + language mới nhận range/tap/xác nhận.
      expect(reader, contains('phraseRange: rangeFor('));
      expect(reader, contains('onPhraseConfirm: confirmFor('));
      expect(reader, contains('onPhraseLongPress: phraseLongPress == null'));
      // Renderer: long-press bắt đầu, chạm mở rộng, ActionChip xác nhận.
      expect(reader, contains('onLongPress: onPhraseLongPress == null'));
      expect(reader, contains("uiText('Đánh giá độ khó từ')"));
      expect(reader, contains("uiText('Huỷ')"));
      // Sheet chọn vùng (không study mode) chấm được — đã cắt ký tự biên.
      expect(reader, contains("Navigator.pop(context, 'rate')"));
      expect(
        reader,
        contains("_rateWord(trimBoundaryPunct(selectedText), 'pi')"),
      );
      // Store ghi type 'phrase' cho input có khoảng trắng (như tab Đọc).
      expect(store, contains('forceType: normalizedWord.contains'));
      expect(store, contains('VocabularyType.phrase'));
    });

    test('store có ratingsForBook cho ôn từ khó', () {
      expect(store, contains('Map<String, DifficultyLevel> ratingsForBook('));
    });

    test('appearance lưu 3 key read-along', () {
      expect(appearance, contains("'tipitaka.reader.read_aloud_passes'"));
      expect(appearance, contains("'tipitaka.reader.read_aloud_gap_ms'"));
      expect(appearance, contains("'tipitaka.reader.read_aloud_repeats'"));
      expect(appearance,
          contains('prefs.setInt(_kReadAloudPasses, _readAloudPasses)'));
    });

    test('library card gắn TipitakaBookCoverage dưới rail', () {
      expect(library, contains('TipitakaBookCoverage('));
      expect(library, contains('bookId: widget.book.id'));
      expect(coverageWidget, contains('computeTipitakaCoverage('));
      expect(coverageWidget, contains('limit: 300'));
    });
  });
}
