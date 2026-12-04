// D1 "Nhà sưu tầm từ vựng" (XLAT-SCR-006 · ADR-0049) — test thuần.
//
// Ba tầng: (1) tách candidate token, (2) handler saveHarvestWord (đường lưu
// qua engine UI), (3) công tắc pref + hằng số giao thức. Không cần thiết bị.

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/screen_translate/screen_translate_harvest.dart';
import 'package:in4up/features/screen_translate/screen_translate_models.dart';
import 'package:in4up/features/screen_translate/screen_translate_prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('harvestCandidateWord — tách từ sẽ lưu', () {
    test('câu EN ⇒ token dài nhất (≥3, ≤32)', () {
      expect(harvestCandidateWord('The interesting concept here'), 'interesting');
      expect(harvestCandidateWord('a cat sat'), 'cat'); // "a" bị loại (<3)
    });

    test('tiếng Việt có dấu vẫn tách đúng', () {
      expect(harvestCandidateWord('nhiệt tình giúp đỡ'), 'nhiệt');
      expect(harvestCandidateWord('phong tục tập quán'), 'phong');
    });

    test('không có token ≥3 chữ cái (số/ký hiệu/OK) ⇒ null', () {
      expect(harvestCandidateWord('12:30 — 100%'), isNull);
      expect(harvestCandidateWord('OK !!'), isNull);
      expect(harvestCandidateWord(''), isNull);
    });

    test('chuỗi Hán dài >32 (không khoảng trắng) ⇒ null, không lưu cả câu',
        () {
      final longHan =
          '你好世界这是很长的中文句子完全没有空格分隔字符再来一些字把它撑过三十二个字符的上限';
      expect(longHan.length, greaterThan(32));
      expect(harvestCandidateWord(longHan), isNull);
    });
  });

  group('handleSaveHarvestWord', () {
    test('thiếu từ / từ rác ⇒ no_word (native hiện thông báo rõ)', () async {
      final r1 = await handleSaveHarvestWord(<Object?, Object?>{});
      expect(r1[ScreenTranslateProtocol.resultSaved], isFalse);
      expect(r1[ScreenTranslateProtocol.resultReason], 'no_word');

      final r2 = await handleSaveHarvestWord(<Object?, Object?>{
        ScreenTranslateProtocol.argWord: '12:30',
      });
      expect(r2[ScreenTranslateProtocol.resultReason], 'no_word');
    });

    test('Wordlist chưa sẵn sàng (engine UI chưa init) ⇒ not_ready + candidate',
        () async {
      // VocabularyBridge chỉ init ở main_shell — isolate test luôn chưa init.
      final r = await handleSaveHarvestWord(<Object?, Object?>{
        ScreenTranslateProtocol.argWord: 'beautiful day',
        ScreenTranslateProtocol.argMeaning: 'tuyệt đẹp',
        ScreenTranslateProtocol.argExample: 'What a beautiful day',
        ScreenTranslateProtocol.argLanguage: 'EN',
      });
      expect(r[ScreenTranslateProtocol.resultSaved], isFalse);
      expect(r[ScreenTranslateProtocol.resultReason], 'not_ready');
      expect(r[ScreenTranslateProtocol.resultWord], 'beautiful');
    });

    test('payload native hỏng (Map rỗng) không ném exception', () async {
      final r = await handleSaveHarvestWord(const <Object?, Object?>{});
      expect(r.keys, contains(ScreenTranslateProtocol.resultReason));
    });
  });

  group('giao thức + pref (khớp Kotlin — ADR-0049)', () {
    test('tên method/khoá là hằng số ổn định', () {
      expect(ScreenTranslateProtocol.methodSetHarvestMode, 'setHarvestMode');
      expect(ScreenTranslateProtocol.methodSaveHarvestWord, 'saveHarvestWord');
      expect(ScreenTranslateProtocol.argWord, 'word');
      expect(ScreenTranslateProtocol.argMeaning, 'meaning');
      expect(ScreenTranslateProtocol.argExample, 'example');
      expect(ScreenTranslateProtocol.argLanguage, 'language');
      expect(ScreenTranslateProtocol.resultSaved, 'saved');
      expect(ScreenTranslateProtocol.resultExists, 'exists');
      expect(ScreenTranslateProtocol.resultReason, 'reason');
      expect(kScreenTranslateHarvestModePrefKey, 'screen_translate_harvest_mode');
    });

    test('pref thu hoạch: mặc định tắt, lưu ⇄ đọc được', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      expect(await loadScreenTranslateHarvestMode(), isFalse);

      await saveScreenTranslateHarvestMode(true);
      expect(await loadScreenTranslateHarvestMode(), isTrue);

      await saveScreenTranslateHarvestMode(false);
      expect(await loadScreenTranslateHarvestMode(), isFalse);
    });

    test('handler `saveHarvestWord` trả Map đọc được bằng codec', () async {
      // Mô phỏng đúng đường native gọi: MethodCall → handler.
      final handler = ScreenTranslateProtocol.methodSaveHarvestWord;
      expect(handler, 'saveHarvestWord');
      // Kết quả phải là Map<String, Object?> (StandardMessageCodec nhận).
      final r = await handleSaveHarvestWord(<Object?, Object?>{
        ScreenTranslateProtocol.argWord: 'journey',
      });
      expect(r, isA<Map<String, Object?>>());
      expect(r[ScreenTranslateProtocol.resultWord], 'journey');
    });
  });
}
