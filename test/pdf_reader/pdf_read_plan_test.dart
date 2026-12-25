// S1 (PDF-STUDY-EXPORT-001): kế hoạch trang của "PDF đọc" — thuần Dart.
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/pdf_reader/services/pdf_read_plan.dart';

void main() {
  test('tài liệu 1 trang: đủ 1 trang, không cắt', () {
    final plan = planReadPdfPages(totalPages: 1);
    expect(plan.pages, [0]);
    expect(plan.omittedCount, 0);
    expect(plan.isTruncated, isFalse);
  });

  test('tài liệu 11 và 20+ trang: đủ trang, đúng thứ tự tăng dần', () {
    for (final n in [11, 25]) {
      final plan = planReadPdfPages(totalPages: n);
      expect(plan.pages, List<int>.generate(n, (i) => i));
      expect(plan.isTruncated, isFalse);
    }
  });

  test('vượt trần: giữ đúng trần đầu tài liệu và đếm phần bị cắt', () {
    final plan = planReadPdfPages(totalPages: 10, maxPages: 4);
    expect(plan.pages, [0, 1, 2, 3]);
    expect(plan.omittedCount, 6);
    expect(plan.isTruncated, isTrue);
  });

  test('trần mặc định là kPdfReadMaxPages', () {
    final plan = planReadPdfPages(totalPages: kPdfReadMaxPages + 5);
    expect(plan.pages.length, kPdfReadMaxPages);
    expect(plan.omittedCount, 5);
  });

  test('0 trang hoặc trần âm: kế hoạch rỗng, không ném lỗi', () {
    expect(planReadPdfPages(totalPages: 0).pages, isEmpty);
    expect(planReadPdfPages(totalPages: -3).pages, isEmpty);
    final capped = planReadPdfPages(totalPages: 5, maxPages: -1);
    expect(capped.pages, isEmpty);
    expect(capped.omittedCount, 5);
  });
}
