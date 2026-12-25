// PDF-SPEECH-AUDIT-001 (THƯ-26, triệu chứng 1) — đường tiến độ của thanh
// đọc to PDF không được "tải mãi" khi chưa bấm Phát.
//
// Owner 1.40.7+52 mô tả: ở bottom của PDF reader, dưới dòng "Đọc to theo
// câu" và bên trái các nút lùi/câu kế, có một đường thẳng chạy ánh sáng xanh
// liên tục như đang loading; chỉ khi bấm phát âm thanh thì nó mới ngưng.
// Đó là `LinearProgressIndicator` trong `pdf_tts_bar.dart`: khi `value`
// là `null` nó ở chế độ indeterminate (quét đoạn sáng vô hạn). Trước đây
// trạng thái idle cũng cho `null` — nay idle phải là `0.0` determinate.
//
// `null` (indeterminate) chỉ còn đúng một trường hợp hợp lệ: phiên đọc đã
// mở (`active`) nhưng chưa trích được câu nào — và `extractSentences` đã có
// timeout 12s nên trường hợp này không quay vô hạn được nữa.
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/pdf_reader/widgets/pdf_tts_bar.dart';

void main() {
  group('PDF-SPEECH-AUDIT-001 — pdfTtsProgressValue (đường tiến độ thanh đọc)',
      () {
    test('idle, chưa có cue nào: 0.0 determinate — KHÔNG null (hết "tải mãi")',
        () {
      final v = pdfTtsProgressValue(
        active: false,
        totalCues: 0,
        readingCueIndex: -1,
      );
      expect(v, isNotNull, reason: 'idle mà null = indeterminate quét mãi');
      expect(v, 0.0);
    });

    test('idle nhưng còn sót cue của phiên trước: vẫn 0.0 (đường trống)', () {
      expect(
        pdfTtsProgressValue(active: false, totalCues: 12, readingCueIndex: 9),
        0.0,
      );
    });

    test('đang nạp phiên (active) nhưng chưa có câu: null indeterminate tạm',
        () {
      expect(
        pdfTtsProgressValue(active: true, totalCues: 0, readingCueIndex: -1),
        isNull,
      );
    });

    test('vừa chuyển playing (index = -1): 0.0 determinate, không null', () {
      final v = pdfTtsProgressValue(
        active: true,
        totalCues: 12,
        readingCueIndex: -1,
      );
      expect(v, isNotNull);
      expect(v, 0.0);
    });

    test('đang phát: phân số theo câu đang đọc', () {
      expect(
        pdfTtsProgressValue(active: true, totalCues: 12, readingCueIndex: 0),
        1 / 12,
      );
      expect(
        pdfTtsProgressValue(active: true, totalCues: 4, readingCueIndex: 1),
        0.5,
      );
      expect(
        pdfTtsProgressValue(active: true, totalCues: 12, readingCueIndex: 11),
        1.0,
      );
    });

    test('index tràn khỏi danh sách: kẹp ở 1.0 (không vượt đường tiến độ)',
        () {
      expect(
        pdfTtsProgressValue(active: true, totalCues: 3, readingCueIndex: 99),
        1.0,
      );
    });
  });
}
