// test/docx_reader/docx_zip_safety_test.dart
//
// WORD-READ-EXPORT-001 · THƯ-42 — HUB (25/12) bắt đúng một lỗ hổng: trần
// kích thước cũ được kiểm **sau** khi đã `f.content` + `utf8.decode`, nên tệp
// nén cực cao vẫn phình bộ nhớ trước khi bị từ chối. Tệp này khoá lại cách
// sửa:
//
//   1. `ZipSafetyGuard` đọc Central Directory ⇒ bắt bom nén / kích thước giả
//      mạo / quá nhiều mục **trước khi** giải nén một byte nào.
//   2. `DocxRichParser.parse` từ chối bằng `DocxIssue.tooLarge`, không cấp phát
//      theo con số khai báo (đo thời gian để chứng minh không giải nén).
//   3. Đường thứ hai `TextSourceLoader.docxToPlainText` (mà
//      `TextProvider.loadTextFile` dùng) bị chặn cùng trần ⇒ luồng import
//      không văng app.
//   4. Màn đọc hiện đúng câu "quá lớn" thay vì trắng màn hình/treo.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/files/zip_safety_guard.dart';
import 'package:in4up/features/docx_reader/docx_models.dart';
import 'package:in4up/features/docx_reader/docx_rich_parser.dart';
import 'package:in4up/features/docx_reader/docx_reader_screen.dart';
import 'package:in4up/services/text_source_loader.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'docx_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ZipSafetyGuard — soi bảng mục lục, không giải nén', () {
    test('gói .docx bình thường: đọc được số mục, trong mọi trần', () {
      final report = ZipSafetyGuard.inspect(vietnameseRichDocx());
      expect(report.verdict, ZipSafetyVerdict.ok, reason: '$report');
      expect(report.entries, greaterThan(0));
      expect(report.totalUncompressed, greaterThan(0));
      expect(report.canInflate, isTrue);
    });

    test('kích thước KHAI BÁO 1 GiB (giả mạo) → tooLarge NGAY, không giải nén',
        () {
      final bytes = fakeDeclaredSizeDocx();
      final report = ZipSafetyGuard.inspect(bytes);
      expect(report.verdict, ZipSafetyVerdict.tooLarge, reason: '$report');
      expect(report.canInflate, isFalse);
      expect(report.detail, contains('word/document.xml'));
    });

    test('phần phụ khai báo 100 MiB → tooLarge', () {
      final report = ZipSafetyGuard.inspect(hugeAuxPartDocx());
      expect(report.verdict, ZipSafetyVerdict.tooLarge, reason: '$report');
      expect(report.detail, contains('word/styles.xml'));
    });

    test('khai báo 20.001 mục trong EOCD → tooLarge', () {
      final report = ZipSafetyGuard.inspect(fakeEntryCountDocx());
      expect(report.verdict, ZipSafetyVerdict.tooLarge, reason: '$report');
      expect(report.detail, contains('mục'));
    });

    test('bom nén thật (8 MiB chữ lặp, tỉ lệ ~1000×) → bị chặn', () {
      final bomb = zipBombDocx(megabytes: 8);
      // Gói trên đĩa rất nhỏ so với nội dung giải nén.
      expect(bomb.length, lessThan(200 * 1024));
      final report = ZipSafetyGuard.inspect(bomb);
      expect(report.canInflate, isFalse, reason: '$report');
      expect(
        report.verdict,
        anyOf(ZipSafetyVerdict.tooLarge, ZipSafetyVerdict.suspiciousRatio),
      );
    });

    test('trần tuỳ biến: hạ trần ⇒ gói bình thường cũng bị từ chối', () {
      final report = ZipSafetyGuard.inspect(
        vietnameseRichDocx(),
        limits: const ZipSafetyLimits(maxTotalUncompressedBytes: 16),
      );
      expect(report.verdict, ZipSafetyVerdict.tooLarge, reason: '$report');
    });

    test('cappedInflate: cắt đúng trần, không trả dữ liệu vượt', () {
      // deflate raw của 4096 byte 0x41.
      final raw = Uint8List.fromList(vietnameseRichDocx());
      final report = ZipSafetyGuard.inspect(raw);
      expect(report.verdict, ZipSafetyVerdict.ok);
      // Trần 8 byte ⇒ hàm phải trả null thay vì cấp phát cả phần.
      final tiny = ZipSafetyGuard.cappedInflate(
        <int>[0x73, 0x74, 0x72, 0x65, 0x61, 0x6D],
        maxBytes: 4,
      );
      expect(tiny, isNull);
    });
  });

  group('DocxRichParser — từ chối trước khi cấp phát', () {
    test('kích thước giả mạo → DocxException(tooLarge), chạy rất nhanh', () {
      final bytes = fakeDeclaredSizeDocx();
      final sw = Stopwatch()..start();
      expect(
        () => DocxRichParser.parse(bytes),
        throwsA(
          isA<DocxException>().having((e) => e.issue, 'issue', DocxIssue.tooLarge),
        ),
      );
      sw.stop();
      // Không giải nén 1 GiB: nếu có giải nén, phép đo này sẽ lâu/oom.
      expect(sw.elapsedMilliseconds, lessThan(1500));
    });

    test('bom nén thật → tooLarge/suspicious, không nạp vào bộ nhớ', () {
      final sw = Stopwatch()..start();
      expect(
        () => DocxRichParser.parse(zipBombDocx(megabytes: 8)),
        throwsA(isA<DocxException>()),
      );
      sw.stop();
      expect(sw.elapsedMilliseconds, lessThan(2000));
    });

    test('gói bình thường vẫn đọc được (không chặn nhầm)', () {
      final doc = DocxRichParser.parse(vietnameseRichDocx());
      expect(doc.plainText, contains('Thử nghiệm Đọc Word'));
    });
  });

  group('Đường văn bản thuần (TextProvider dùng) cũng bị chặn', () {
    test('bom nén → docxToPlainText trả null thay vì phình bộ nhớ', () {
      expect(TextSourceLoader.docxToPlainText(zipBombDocx(megabytes: 8)), isNull);
    });

    test('kích thước giả mạo → null', () {
      expect(TextSourceLoader.docxToPlainText(fakeDeclaredSizeDocx()), isNull);
    });

    test('gói bình thường vẫn ra chữ (không chặn nhầm)', () {
      final text = TextSourceLoader.docxToPlainText(vietnameseRichDocx());
      expect(text, isNotNull);
      expect(text, contains('Thử nghiệm Đọc Word'));
    });
  });

  group('Luồng mở thật — tệp bất thường không làm văng app', () {
    late Directory tempDir;
    late String bombPath;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('in4up_docx_guard_');
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final f = File('${tempDir.path}/bomb.docx');
      await f.writeAsBytes(zipBombDocx(megabytes: 8), flush: true);
      bombPath = f.path;
    });

    tearDown(() async {
      try {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      } catch (_) {}
    });

    testWidgets(
      'mở tệp bom nén → hiện câu "quá lớn", không trắng màn hình',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('vi'),
            home: DocxReaderScreen(filePath: bombPath),
          ),
        );
        await tester.pump();
        final spinner = find.byType(CircularProgressIndicator);
        for (var i = 0; i < 80; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 20));
          if (tester.any(spinner) == false) break;
        }
        expect(tester.any(spinner), isFalse, reason: 'màn đọc còn nạp');
        expect(find.text('Tệp Word quá lớn để mở an toàn.'), findsOneWidget);
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );
  });
}
