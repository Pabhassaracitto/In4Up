// TTS-CLEAN-001 — bộ lọc chữ cho TTS: đọc NỘI DUNG, không đọc ký hiệu
// trình bày (markdown, gạch đầu dòng, số trang, chú thích [1], emoji…).
//
// Các ca dưới đây cũng được chạy bằng bản port JS khi phát triển (cùng ngữ
// nghĩa RegExp với Dart) — giữ chúng đồng bộ khi đổi luật.

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/tts/tts_speech_text.dart';
import 'package:in4up/features/tts/tts_text_chunker.dart';

void main() {
  group('cleanSpeechLine', () {
    const cases = <List<String>>[
      ['**Xin chào** các bạn', 'Xin chào các bạn'],
      ['Đây là __quan trọng__ và *nghiêng* nhé', 'Đây là quan trọng và nghiêng nhé'],
      ['## Chương 1: Mở đầu', 'Chương 1: Mở đầu'],
      ['### Tiêu đề ###', 'Tiêu đề'],
      ['- Mục thứ nhất', 'Mục thứ nhất'],
      ['• Ý chính', 'Ý chính'],
      ['* Gạch sao', 'Gạch sao'],
      ['> Trích dẫn hay', 'Trích dẫn hay'],
      ['- [ ] Việc cần làm', 'Việc cần làm'],
      ['1. Bước một', '1. Bước một'],
      ['Xem [tài liệu](https://example.com/a) để biết thêm', 'Xem tài liệu để biết thêm'],
      ['Truy cập https://vnexpress.net/abc-123.html ngay', 'Truy cập ngay'],
      ['Theo nghiên cứu [1], [2-4] và chú thích[^a]', 'Theo nghiên cứu và chú thích'],
      ['Einstein²', 'Einstein'],
      ['Chương 1 ............ 12', 'Chương 1'],
      ['Covid-19 năm 2020-2021', 'Covid-19 năm 2020-2021'],
      ['Nhiệt độ -5 độ C', 'Nhiệt độ -5 độ C'],
      ['Ngôn ngữ C++ và 2*3*4 = 24', 'Ngôn ngữ C++ và 2*3*4 = 24'],
      ['biến tên_biến_mới và snake_case_name', 'biến tên_biến_mới và snake_case_name'],
      ['Hôm nay vui quá 😀🎉 phải không?', 'Hôm nay vui quá phải không?'],
      ['Gia đình 👨\u{200d}👩\u{200d}👧 hạnh phúc', 'Gia đình hạnh phúc'],
      ['ăn → eat', 'ăn, eat'],
      ['| Từ | Nghĩa | Loại |', 'Từ, Nghĩa, Loại'],
      ['|---|---|---|', ''],
      ['-----', ''],
      ['* * *', ''],
      ['```dart', ''],
      ['Dùng lệnh `flutter run` để chạy', 'Dùng lệnh flutter run để chạy'],
      ['Điền vào chỗ trống: ______', 'Điền vào chỗ trống'],
      ['Xuống dòng<br>tiếp', 'Xuống dòng tiếp'],
      ['x < y và y > z', 'x < y và y > z'],
      ['Vâng...', 'Vâng...'],
      ['😀', ''],
      ['12', '12'],
      ['~~bỏ~~ giữ', 'bỏ giữ'],
      ['Sinhala ශ්\u{200d}රී ලංකා', 'Sinhala ශ්\u{200d}රී ලංකා'],
      ['Pāli: Namo tassa bhagavato', 'Pāli: Namo tassa bhagavato'],
      ['**Đậm chưa đóng', 'Đậm chưa đóng'],
      ['Giá 1.000.000 đồng (khoảng 40 USD)', 'Giá 1.000.000 đồng (khoảng 40 USD)'],
      ['Câu hỏi: bạn là ai ?', 'Câu hỏi: bạn là ai?'],
    ];
    for (final c in cases) {
      test('«${c[0]}»', () => expect(cleanSpeechLine(c[0]), c[1]));
    }
  });

  group('isPageMarkerLine', () {
    const cases = <String, bool>{
      '12': true,
      '- 12 -': true,
      '— 3 —': true,
      'Trang 12': true,
      'Page 3 of 10': true,
      '12/300': true,
      'p. 4': true,
      '12 tháng 3': false,
      'Chương 12': false,
      '3.5': false,
    };
    cases.forEach((line, expected) {
      test('«$line» ⇒ $expected', () => expect(isPageMarkerLine(line), expected));
    });
  });

  group('speechTextForTts (cả văn bản)', () {
    const cases = <List<String>>[
      ['Dòng một\n12\nDòng hai', 'Dòng một\nDòng hai'],
      ['12', '12'],
      ['# Bài 1\n\n**Từ mới**: con mèo 🐱\n- Trang 5\n\n— 5 —', 'Bài 1\nTừ mới: con mèo\nTrang 5'],
      ['Câu một.\r\nCâu hai.', 'Câu một.\nCâu hai.'],
      ['   ', ''],
    ];
    for (final c in cases) {
      test(c[0].replaceAll('\n', '⏎'), () => expect(speechTextForTts(c[0]), c[1]));
    }
  });

  group('speechChunksByLine — trùng đoạn với đọc trực tiếp từng dòng', () {
    test('mỗi dòng cắt riêng, giống tab Đọc gọi speak từng dòng', () {
      const doc = '# Bài 1\n**Câu một.** Câu hai dài hơn một chút.\n— 2 —\nCâu ba.';
      final byLine = speechChunksByLine(doc, 200, chunkTextForTts);
      // Tab Đọc: FlutterTtsServiceImpl bỏ dòng số trang, TtsService làm
      // sạch từng dòng rồi cắt bằng chunkTextForTts.
      final live = <String>[
        for (final line in doc.split('\n'))
          if (!isPageMarkerLine(line))
            ...chunkTextForTts(speechTextForTts(line), 200),
      ];
      expect(byLine, live);
      expect(byLine, isNot(contains('— 2 —')));
      expect(byLine.join(' '), isNot(contains('**')));
    });

    test('clean: false ⇒ giữ nguyên văn (chỉ bỏ dòng trống)', () {
      final raw = speechChunksByLine('**A**\n\n- b', 200, chunkTextForTts,
          clean: false);
      expect(raw, ['**A**', '- b']);
    });
  });
}
