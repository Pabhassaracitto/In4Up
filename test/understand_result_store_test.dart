// Kho kết quả THEO CÂU của tab Hiểu — để «Nói lại» và «Dịch lại» có số thật.
//
// Trước bản này hai cổng đó chỉ nói được "có máy đo ở màn khác", còn con số thì
// không tới được màn Hiểu: kết quả shadowing và kết quả luyện dịch không có kho
// chung nào theo câu. Test này khoá ba tính chất:
//   1. Khoá theo **câu đã chuẩn hoá** — hai màn gặp nhau ở cùng một câu.
//   2. **Chưa làm ⇒ `null`**, không phải 0.0 (0.0 = đã làm và trượt).
//   3. Hai chỗ ghi thật sự nối vào kho (source-pin), không chỉ là hàm trang trí.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/screens/understand_mode/models/understand_deep_sections.dart';
import 'package:in4up/screens/understand_mode/models/understand_result_store.dart';

String _code(String path) => File(path)
    .readAsStringSync()
    .split('\n')
    .where((line) => !line.trimLeft().startsWith('//'))
    .join('\n');

void main() {
  group('UnderstandResultStore', () {
    test('chưa ai làm gì ⇒ null, KHÔNG phải 0.0', () {
      final store = UnderstandResultStore();
      expect(store.paraphraseFor('Mắt không đọc từng cụm.'), isNull);
      expect(store.retranslateFor('Mắt không đọc từng cụm.'), isNull);
    });

    test('ghi rồi đọc lại đúng số, hai cổng độc lập', () {
      final store = UnderstandResultStore();
      const sentence = 'The old man gave his son a book.';
      store.recordParaphrase(sentence, 0.82);
      store.recordRetranslate(sentence, 0.45);

      expect(store.paraphraseFor(sentence), 0.82);
      expect(store.retranslateFor(sentence), 0.45);
      // Cổng này không ghi đè cổng kia.
      store.recordParaphrase(sentence, 0.91);
      expect(store.retranslateFor(sentence), 0.45);
      expect(store.paraphraseFor(sentence), 0.91);
    });

    test('khoá chuẩn hoá: khoảng trắng và hoa/thường không làm mất số', () {
      final store = UnderstandResultStore();
      store.recordParaphrase('  Mắt   không đọc từng cụm.  ', 0.7);
      expect(store.paraphraseFor('mắt không đọc từng cụm.'), 0.7);
      expect(store.paraphraseFor('MẮT KHÔNG ĐỌC TỪNG CỤM.'), 0.7);
    });

    test('câu khác thì không lẫn số', () {
      final store = UnderstandResultStore();
      store.recordRetranslate('Câu một.', 0.9);
      expect(store.retranslateFor('Câu hai.'), isNull);
    });

    test('bỏ qua dữ liệu vô lý: điểm ngoài 0..1, câu rỗng', () {
      final store = UnderstandResultStore();
      store.recordParaphrase('Câu một.', 1.4);
      store.recordParaphrase('Câu một.', -0.2);
      store.recordParaphrase('   ', 0.5);
      expect(store.paraphraseFor('Câu một.'), isNull);
    });

    test('giữ lần gần nhất (không giữ kỷ lục cũ)', () {
      final store = UnderstandResultStore();
      store.recordRetranslate('Câu một.', 0.95);
      store.recordRetranslate('Câu một.', 0.55);
      expect(store.retranslateFor('Câu một.'), 0.55);
    });

    test('có ghi ⇒ báo cho màn Hiểu vẽ lại', () {
      final store = UnderstandResultStore();
      var notified = 0;
      store.addListener(() => notified++);
      store.recordParaphrase('Câu một.', 0.5);
      store.recordRetranslate('Câu một.', 0.5);
      expect(notified, 2);
    });
  });

  group('Số đo đi vào 5 cổng', () {
    test('có điểm ⇒ cổng có value + ghi chú kèm số và nguồn', () {
      final readings = buildGateReadings(
        sentenceText: 'The old man gave his son a book.',
        paraphraseScore: 0.82,
        retranslateScore: 0.45,
      );
      final byGate = <UnderstandGate, UnderstandGateReading>{
        for (final r in readings) r.gate: r,
      };
      expect(byGate[UnderstandGate.paraphrase]!.value, 0.82);
      expect(byGate[UnderstandGate.paraphrase]!.note, contains('0.82'));
      expect(byGate[UnderstandGate.paraphrase]!.note, contains('Shadowing'));

      expect(byGate[UnderstandGate.retranslate]!.value, 0.45);
      expect(byGate[UnderstandGate.retranslate]!.note, contains('0.45'));
      expect(byGate[UnderstandGate.retranslate]!.note, contains('Luyện dịch'));
    });

    test('không truyền điểm ⇒ vẫn null + nói rõ đo ở đâu', () {
      final readings = buildGateReadings(sentenceText: 'x y z');
      final byGate = <UnderstandGate, UnderstandGateReading>{
        for (final r in readings) r.gate: r,
      };
      expect(byGate[UnderstandGate.paraphrase]!.value, isNull);
      expect(byGate[UnderstandGate.paraphrase]!.note, contains('Nói lại'));
      expect(byGate[UnderstandGate.retranslate]!.value, isNull);
      expect(byGate[UnderstandGate.retranslate]!.note, contains('Viết'));
    });
  });

  group('hai chỗ ghi thật sự nối vào kho', () {
    test('Shadowing ghi «Nói lại» bằng điểm khớp âm vị cả câu', () {
      final code = _code('lib/features/shadowing/providers/shadowing_provider.dart');
      expect(
        code.contains('recordParaphrase(result.originalText, result.overallScore)'),
        isTrue,
        reason: 'shadowing phải ghi kết quả theo CÂU, nếu không Hiểu không có số',
      );
    });

    test('Viết › Luyện dịch ghi «Dịch lại» bằng overlap với bản máy', () {
      final code = _code('lib/screens/read_mode/write_studio_screen.dart');
      expect(
        code.contains('recordRetranslate(sourceText, overlap)'),
        isTrue,
        reason: 'luyện dịch phải ghi overlap theo câu đang dịch',
      );
    });

    test('màn Hiểu đọc kho (không phải hằng số giả)', () {
      final code =
          _code('lib/screens/understand_mode/widgets/understand_deep_sections.dart');
      expect(code.contains('UnderstandResultStore.instance'), isTrue);
      expect(code.contains('paraphraseFor(sentence.text)'), isTrue);
      expect(code.contains('retranslateFor(sentence.text)'), isTrue);
    });
  });
}
