// THƯ-50 (DICT-BUBBLE-AUDIT-001) — hồi quy nâng cấp bong bóng tra từ Android:
// nghĩa gọn trước/mở rộng sau ở tầng dữ liệu Dart + hợp đồng native thu gọn
// thông minh (nhớ vị trí, xoay/thu nhỏ cửa sổ, không tự khởi động lại).
//
// Phần Dart chỉ kiểm tra `DictBubbleEntry.fromEntry` thuần (không DB): phiên
// âm chỉ lấy từ nguồn (field phonetic hoặc IPA cleaner trích được), không đoán.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/dictionary/models/dict_entry.dart';
import 'package:in4up/features/dictionary/services/dict_bubble_lookup.dart';

DictEntry entry({
  String headword = 'hello',
  String definition = 'a greeting',
  String? phonetic,
}) =>
    DictEntry(
      headword: headword,
      definition: definition,
      phonetic: phonetic,
      dictId: 'd1',
    );

void main() {
  group('DictBubbleEntry.fromEntry', () {
    test('keeps headword, source phonetic and compact = full for short text', () {
      final snap = DictBubbleEntry.fromEntry(
        entry(phonetic: '/həˈləʊ/'),
        'TestDict',
        fullText: 'a greeting',
      );
      expect(snap, isNotNull);
      expect(snap!.headword, 'hello');
      expect(snap.phonetic, '/həˈləʊ/');
      expect(snap.sourceLabel, 'TestDict');
      expect(snap.compact, contains('a greeting'));
      expect(snap.text, 'a greeting');
    });

    test('never guesses a phonetic when the source provides none', () {
      final snap = DictBubbleEntry.fromEntry(
        entry(),
        'TestDict',
        fullText: 'a greeting',
      );
      expect(snap, isNotNull);
      expect(snap!.phonetic, isNull);
    });

    test('trims an explicit phonetic and bounds headword length', () {
      final snap = DictBubbleEntry.fromEntry(
        entry(headword: 'w' * 200, phonetic: '  hmm  '),
        'TestDict',
        fullText: 'a greeting',
      );
      expect(snap, isNotNull);
      expect(snap!.phonetic, 'hmm');
      expect(snap.headword.runes.length, 120);
    });

    test('falls back to full text when compact is empty, null when both empty', () {
      final fallback = DictBubbleEntry.fromEntry(
        entry(definition: ''),
        'TestDict',
        fullText: 'fallback text',
      );
      expect(fallback, isNotNull);
      expect(fallback!.compact, 'fallback text');

      final none = DictBubbleEntry.fromEntry(
        entry(definition: ''),
        'TestDict',
        fullText: '   ',
      );
      expect(none, isNull);
    });

    test('result toMap carries structured entries alongside flat lines', () {
      final snap = DictBubbleEntry.fromEntry(
        entry(phonetic: '/x/'),
        'TestDict',
        fullText: 'a greeting',
      )!;
      final map = const DictBubbleResult(
        lines: ['TestDict: a greeting'],
      ).toMap();
      expect(map['lines'], ['TestDict: a greeting']);

      final withEntries = DictBubbleResult(
        lines: const ['TestDict: a greeting'],
        entries: [snap],
      ).toMap();
      final entries = withEntries['entries'] as List<Object?>;
      expect(entries, hasLength(1));
      final first = entries.single as Map<String, Object?>;
      expect(first['headword'], 'hello');
      expect(first['phonetic'], '/x/');
      expect(first['source'], 'TestDict');
      expect(first['text'], 'a greeting');
    });
  });

  group('native contract', () {
    final service = File(
      'android/app/src/main/kotlin/com/in4up/dictionary/DictionaryBubbleService.kt',
    ).readAsStringSync();
    final lookup = File(
      'lib/features/dictionary/services/dict_bubble_lookup.dart',
    ).readAsStringSync();

    test('smart collapse: remembered position, fresh bounds, resize safe', () {
      expect(service, contains('KEY_POS_X'));
      expect(service, contains('putInt(KEY_POS_X'));
      expect(service, contains('bubbleBounds()'));
      expect(service, contains('registerDisplayListener'));
      expect(service, contains('onConfigurationChanged'));
      expect(service, contains('panelTargetSize()'));
      // Never auto-restarts: off stays off until the user opts in again.
      expect(service, contains('START_NOT_STICKY'));
      expect(service, isNot(contains('ClipboardManager')));
      expect(service, isNot(contains('MediaProjection')));
    });

    test('meaning-first rendering with an expand toggle', () {
      expect(service, contains('renderResult()'));
      expect(service, contains('parseEntries'));
      expect(service, contains('R.string.dict_bubble_show_more'));
      expect(service, contains('R.string.dict_bubble_show_less'));
      expect(lookup, contains('DictBubbleEntry.fromEntry'));
    });

    test('show more/less strings exist in every bubble locale, localized', () {
      const dirs = [
        'values',
        'values-vi',
        'values-hi',
        'values-ja',
        'values-my',
        'values-si',
        'values-th',
        'values-zh',
        'values-zh-rTW',
      ];
      for (final dir in dirs) {
        final file = File(
          'android/app/src/main/res/$dir/strings_dictionary_bubble.xml',
        );
        expect(file.existsSync(), isTrue, reason: '$dir missing');
        final body = file.readAsStringSync();
        expect(body, contains('dict_bubble_show_more'), reason: dir);
        expect(body, contains('dict_bubble_show_less'), reason: dir);
      }
      final dflt = File(
        'android/app/src/main/res/values/strings_dictionary_bubble.xml',
      ).readAsStringSync();
      expect(dflt, contains('Show more'));
      // Locale rule #5: non-vi locales must not carry Vietnamese UI text.
      expect(dflt, isNot(contains('Xem thêm')));
      final vi = File(
        'android/app/src/main/res/values-vi/strings_dictionary_bubble.xml',
      ).readAsStringSync();
      expect(vi, contains('Xem thêm'));
    });
  });
}
