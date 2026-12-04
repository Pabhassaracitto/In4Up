// Khóa chuẩn hoá từ vựng dùng chung — hợp đồng giữa đường GHI độ khó và
// đường ĐỌC lại (hydration). Vi phạm hợp đồng này = màu độ khó ghi hôm nay
// mất vào ngày mai với từ có dấu (bug thật đã có trong bản cũ `[^\w']`).
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up_core/vocab_level_difficulty.dart';
import 'package:in4up/services/syntax_highlighter_service.dart';

void main() {
  group('normalizeVocabKey', () {
    test('giữ dấu Pāli — dhammā và dhamma không được gộp', () {
      expect(normalizeVocabKey('Dhammā'), 'dhammā');
      expect(normalizeVocabKey('dhammā,'), 'dhammā');
      expect(normalizeVocabKey('dhammā'), isNot(equals(normalizeVocabKey('dhamma'))));
    });

    test('giữ dấu tiếng Việt', () {
      expect(normalizeVocabKey('cá'), 'cá');
      expect(normalizeVocabKey('Cá.'), 'cá');
      expect(normalizeVocabKey('ếch'), 'ếch');
      expect(normalizeVocabKey('  Việtệt! '), 'việtệt');
    });

    test('bỏ dấu câu/ngoặc quanh từ, hạ chữ thường', () {
      expect(normalizeVocabKey('(Buddha)'), 'buddha');
      expect(normalizeVocabKey('“sutta”'), 'sutta');
      expect(normalizeVocabKey("'Tis"), "'tis");
    });

    test('token chỉ chứa dấu câu → khoá rỗng', () {
      expect(normalizeVocabKey('“'), isEmpty);
      expect(normalizeVocabKey(''), isEmpty);
      expect(normalizeVocabKey('  '), isEmpty);
    });

    test('khớp EXACT đường hydrate SyntaxHighlighterService.cleanToken', () {
      // Hợp đồng đồng bộ: khoá ghi vào kho phải tra lại được khi phân tích
      // văn bản. Hai hàm phải ra cùng chuỗi trên mọi token thực tế.
      const samples = [
        'Dhammā,',
        '“sutta”',
        'cá',
        'ếch',
        "don't",
        'Buddha.',
        'Namo tassa',
        'Việt Nam',
        'ānāpānasati',
      ];
      for (final token in samples) {
        expect(
          normalizeVocabKey(token),
          SyntaxHighlighterService.cleanToken(token),
          reason: 'khoá lệch nhau với token "$token"',
        );
      }
    });
  });
}
