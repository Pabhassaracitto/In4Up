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
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/pdf_reader/services/pdf_geometry.dart';
import 'package:in4up/features/pdf_reader/services/pdf_text_extractor.dart';
import 'package:pdfrx/pdfrx.dart' show PdfRect;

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

  // ── Phản hồi HUB trên PR #377: timeout/lỗi loadText KHÔNG được bị cache
  // thành trang rỗng. Fail-trước/pass-sau: bản cũ bắt TimeoutException rồi
  // cache [] (cả 3 test đầu đều đỏ trên bản cũ: không ném, calls kẹt ở 1,
  // trang mất chữ tới khi xoá cache). Bản mới phân biệt hẳn ba trường hợp:
  // thất bại (ném, không cache, thử lại được) / rỗng thật (cache []) /
  // thành công (cache theo trang). Loader giả lập qua seam production
  // `extractSentencesFromLoader` mà `extractSentences` thật đang dùng.
  group('PDF-SPEECH-AUDIT-001 — nạp chữ thất bại không bị cache rỗng', () {
    ({String fullText, List<PdfRect> charRects}) pageOf(String text) =>
        (fullText: text, charRects: const []);

    test(
        'timeout: ném PdfSentenceLoadException(isTimeout=true), không cache, '
        'kết quả về muộn bị bỏ qua, thử lại thành công', () async {
      final ex = PdfTextExtractor();
      var calls = 0;
      final hang = Completer<({String fullText, List<PdfRect> charRects})?>();

      Object? error;
      try {
        await ex.extractSentencesFromLoader(
          7,
          () {
            calls++;
            return hang.future;
          },
          timeout: const Duration(milliseconds: 30),
        );
      } catch (e) {
        error = e;
      }
      expect(error, isA<PdfSentenceLoadException>());
      final failure = error! as PdfSentenceLoadException;
      expect(failure.isTimeout, isTrue);
      expect(failure.pageIndex, 7);
      expect(calls, 1);

      // loadText về muộn SAU timeout (người dùng đã Stop/thử lại): kết quả
      // này không được ghi cache — lần gọi sau vẫn phải nạp lại thật.
      hang.complete(pageOf('Late arrival text.'));
      await Future<void>.delayed(const Duration(milliseconds: 10));

      final cues = await ex.extractSentencesFromLoader(
        7,
        () async {
          calls++;
          return pageOf('Recovered text.');
        },
        timeout: const Duration(seconds: 1),
      );
      expect(calls, 2, reason: 'thất bại không cache → phải gọi loader lại');
      expect(cues.single.speakText, 'Recovered text.');
    });

    test(
        'loader ném lỗi: bọc thành PdfSentenceLoadException(isTimeout=false), '
        'không cache, thử lại thành công', () async {
      final ex = PdfTextExtractor();
      var calls = 0;

      await expectLater(
        ex.extractSentencesFromLoader(
          3,
          () async {
            calls++;
            throw StateError('pdfium died');
          },
          timeout: const Duration(seconds: 1),
        ),
        throwsA(
          isA<PdfSentenceLoadException>().having(
            (e) => e.isTimeout,
            'isTimeout',
            isFalse,
          ),
        ),
      );

      final cues = await ex.extractSentencesFromLoader(
        3,
        () async {
          calls++;
          return pageOf('Back again.');
        },
        timeout: const Duration(seconds: 1),
      );
      expect(calls, 2);
      expect(cues.single.speakText, 'Back again.');
    });

    test('trang rỗng THẬT (nạp thành công): cache [], lần sau không nạp lại',
        () async {
      final ex = PdfTextExtractor();
      var calls = 0;
      Future<({String fullText, List<PdfRect> charRects})?> loader() async {
        calls++;
        return pageOf('   \n \n  ');
      }

      expect(await ex.extractSentencesFromLoader(9, loader), isEmpty);
      expect(await ex.extractSentencesFromLoader(9, loader), isEmpty);
      expect(calls, 1,
          reason: 'rỗng thật được cache — phân biệt với thất bại ở trên');
    });

    test('loader trả null (trang không lớp chữ): [] có cache, không ném',
        () async {
      final ex = PdfTextExtractor();
      var calls = 0;
      Future<({String fullText, List<PdfRect> charRects})?> loader() async {
        calls++;
        return null;
      }

      expect(await ex.extractSentencesFromLoader(4, loader), isEmpty);
      expect(await ex.extractSentencesFromLoader(4, loader), isEmpty);
      expect(calls, 1);
    });

    test('thành công: cache theo từng trang, trang khác độc lập', () async {
      final ex = PdfTextExtractor();
      var callsPage1 = 0;
      var callsPage2 = 0;

      final first = await ex.extractSentencesFromLoader(
        1,
        () async {
          callsPage1++;
          return pageOf('Page one text.');
        },
      );
      final again = await ex.extractSentencesFromLoader(
        1,
        () async {
          callsPage1++;
          return pageOf('Page one text.');
        },
      );
      final page2 = await ex.extractSentencesFromLoader(
        2,
        () async {
          callsPage2++;
          return pageOf('Page two text.');
        },
      );

      expect(first.single.speakText, 'Page one text.');
      expect(again.single.speakText, 'Page one text.');
      expect(callsPage1, 1, reason: 'trang 1 đã cache sau lần nạp đầu');
      expect(callsPage2, 1, reason: 'trang 2 nạp độc lập với trang 1');
      expect(page2.single.speakText, 'Page two text.');
      expect(page2.single.pageIndex, 2);
    });
  });

  // ── Lane THƯ-31 (PR #379, commit fbb68628) đo bằng PDFium thật: rect PDF
  // có top > bottom (gốc dưới-trái, xem pdf_geometry.dart) nên `Rect.height`
  // ÂM. Bộ lọc cũ `r.height <= 0` trong `_rectPartsFromCharRects` loại mọi
  // ô chữ → `lineRects` luôn rỗng với PDF thật → karaoke không tô sáng,
  // không tự cuộn, và `isUsable` luôn false. Test này mô phỏng đúng dạng
  // `charRects` của pdfrx (một rect/ký tự, top > bottom): bản cũ đỏ toàn bộ.
  // Đối chiếu PDFium thật nằm ở pdf_real_viewer_test (cùng workflow CI).
  group('THƯ-31/PDF-SPEECH-AUDIT-001 — lineRects với toạ độ PDF (top > bottom)',
      () {
    test('cue có lineRects vẽ được và isUsable=true', () {
      const text = 'Hello world.\nSecond line here.';
      final charRects = <PdfRect>[];
      var x = 0.0;
      for (final ch in text.split('')) {
        if (ch == '\n') {
          charRects.add(PdfRect(0, 100, 0, 90));
          x = 0;
          continue;
        }
        // top = 100 > bottom = 90: đúng quy ước không gian PDF của pdfrx.
        charRects.add(PdfRect(x, 100, x + 6, 90));
        x += 6;
      }

      final cues = PdfTextExtractor().buildSentencesFromText(text, charRects);

      expect(cues, hasLength(2));
      for (final cue in cues) {
        expect(cue.lineRects, isNotEmpty,
            reason: 'lineRects rỗng = karaoke không tô được');
        expect(cue.lineRects.every(isPaintablePdfRect), isTrue);
        expect(pdfRectHeight(cue.bounds), greaterThan(0));
        expect(cue.isUsable, isTrue);
      }
    });
  });
}
