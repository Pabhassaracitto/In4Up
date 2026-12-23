// PDF-SPEECH-AUDIT-001 — seam test tách câu thuần (không cần pdfrx).
//
// Kiểm trực tiếp `PdfTextExtractor.buildSentencesFromText` — hàm tách câu THUẦN
// vừa được tách ra từ `extractSentences` để có thể test mà không cần trình đọc
// PDF. Phủ các tiêu chí nghiệm thu: xuống dòng không dấu chấm (gộp, không
// khựng), xuống dòng có dấu chấm (tách), tiêu đề đứng riêng, đoạn quá dài,
// thứ tự/offset, và nội dung không Latin (ngôn ngữ).
//
// Lưu ý: bộ lọc giữ cue dùng `RegExp(r'[^\w]')` (ASCII, không `unicode:true`)
// trong `buildSentencesFromText` — ngoài phạm vi thư này, nên test tiếng Việt
// dùng kèm ký tự ASCII (số) để vượt qua bộ lọc đó một cách xác định.
//
// Hợp đồng của hàm: MỘT cue phủ một nhóm DÒNG vật lý của PDF (line-based) —
// nhiều câu trên CÙNG một dòng vật lý vẫn là một cue (phần chunking theo độ
// dài do TTS lo sau đó). Các test dưới đây vì vậy đặt mỗi câu trên dòng riêng,
// đúng dạng `fullText` mà pdfrx trả về.
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/pdf_reader/services/pdf_text_extractor.dart';

void main() {
  final extractor = PdfTextExtractor();

  group('PDF-SPEECH-AUDIT-001 — tách câu (seam, không pdfrx)', () {
    test('xuống dòng KHÔNG dấu chấm (thân văn bản bẻ gãy) → GỘP, không khựng',
        () {
      // Mỗi dòng ngắn, không dấu chấm, không dòng trống ở giữa → MỘT câu.
      final cues = extractor.buildSentencesFromText(
        'The cat sat on\nthe red mat and\nlooked around the room',
      );
      expect(cues, hasLength(1));
      expect(cues.single.speakText,
          'The cat sat on the red mat and looked around the room');
    });

    test('xuống dòng CÓ dấu chấm → tách đúng từng câu', () {
      final cues = extractor.buildSentencesFromText(
        'The cat sat.\nThe dog ran.\nThe bird flew.',
      );
      expect(cues, hasLength(3));
      expect(cues[0].speakText, 'The cat sat.');
      expect(cues[1].speakText, 'The dog ran.');
      expect(cues[2].speakText, 'The bird flew.');
    });

    test('tiêu đề đứng riêng (có dòng trống phía sau) → câu riêng', () {
      final cues = extractor.buildSentencesFromText(
        'Chapter 1\n\nThe story begins here.\nIt continues.',
      );
      expect(cues, hasLength(3));
      expect(cues[0].speakText, 'Chapter 1');
      expect(cues[1].speakText, 'The story begins here.');
      expect(cues[2].speakText, 'It continues.');
    });

    test('tiêu đề KHÔNG có dòng trống phía sau (bẻ gãy giữa câu) → GỘP', () {
      // Trước đây "Chapter one" bị tách thành câu riêng → khựng khi đọc.
      // Nay phải gộp vào câu tiếp theo vì không có ngắt đoạn thật.
      final cues = extractor.buildSentencesFromText(
        'Chapter one\nsays the story starts now.',
      );
      expect(cues, hasLength(1));
      expect(cues.single.speakText, 'Chapter one says the story starts now.');
    });

    test('đoạn quá dài (>=300 ký tự) → dứt đoạn để không thành câu quá dài', () {
      final a = 'word ' * 50; // ~250 ký tự
      final b = 'more ' * 20; // nối vào > 300
      final c = 'tail end.';
      final cues = extractor.buildSentencesFromText('$a\n$b\n$c');
      expect(cues.length, greaterThanOrEqualTo(2));
      expect(cues.last.speakText, 'tail end.');
    });

    test('thứ tự và offset tăng dần, mỗi cue có offset hợp lệ', () {
      final full = 'First sentence.\nSecond sentence.\nThird sentence.';
      final cues = extractor.buildSentencesFromText(full);
      expect(cues, hasLength(3));
      for (var i = 0; i < cues.length; i++) {
        expect(cues[i].startOffset, lessThan(cues[i].endOffset),
            reason: 'cue $i phải có start < end');
        if (i > 0) {
          expect(cues[i - 1].endOffset, lessThan(cues[i].startOffset),
              reason: 'cue phải theo thứ tự offset tăng dần');
        }
      }
    });

    test('dòng cuối KHÔNG dấu chấm vẫn được phát hành (không rớt câu)', () {
      final cues = extractor.buildSentencesFromText(
        'This one ends with a period.\nThis one does not',
      );
      expect(cues, hasLength(2));
      expect(cues[1].speakText, 'This one does not');
    });

    test('nội dung không Latin (có kèm ASCII) vẫn gộp đúng khi bẻ gãy giữa câu',
        () {
      // Tiếng Việt bẻ gãy giữa câu; "2024" giữ cho vượt bộ lọc [^\w] ASCII.
      final cues = extractor.buildSentencesFromText(
        'Tiếng Việt nhà em\ncó con mèo năm 2024',
      );
      expect(cues, hasLength(1));
      expect(cues.single.speakText, 'Tiếng Việt nhà em có con mèo năm 2024');
    });

    test('trang rỗng → không có cue (vòng đọc sẽ bỏ qua/nhảy trang)', () {
      expect(extractor.buildSentencesFromText('   \n\n  \n'), isEmpty);
    });
  });
}
