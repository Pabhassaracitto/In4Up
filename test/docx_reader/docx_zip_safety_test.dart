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
//
// HUB rà 26/12 (đúng): soi bảng mục lục vẫn chưa đủ nếu nơi đọc còn dùng
// `ArchiveFile.content`. Nhóm test thứ 5 khoá lại đường đọc mới
// (`ZipCappedReader`): trần áp TRONG lúc inflate + đối chiếu khai báo, với
// fixture **khai nhỏ hơn dữ liệu thật** ở cả Central Directory lẫn local
// header. Bằng chứng "không cấp phát quá trần" là `producedBytes` (số byte bộ
// giải nén đã sinh ra) — không chỉ là đo thời gian.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/files/image_safety.dart';
import 'package:in4up/core/files/zip_safety_guard.dart';
import 'package:in4up/features/docx_reader/docx_document_view.dart';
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

    test('cappedInflateChecked: chạm trần là dừng, báo số byte đã sinh', () {
      // Dữ liệu nén thật của một phần tử trong gói chuẩn.
      final bom = zipBombDocx(megabytes: 1);
      final reader = ZipCappedReader.open(bom, limits: const ZipSafetyLimits());
      expect(reader, isNotNull);
      // Trần 4 KiB trong khi phần giải nén ~1 MiB ⇒ phải cắt ở trần.
      final result = reader!.read('word/document.xml', maxBytes: 4096);
      expect(result.status, ZipReadStatus.tooLarge, reason: '$result');
      expect(result.bytes, isEmpty, reason: 'không được trả dữ liệu đã cắt');
      // Bằng chứng bộ nhớ: chỉ hơn trần đúng một khối của bộ giải nén.
      expect(result.producedBytes, lessThanOrEqualTo(4096 + 64 * 1024));
      // Dữ liệu không phải deflate ⇒ phải trả null (fail-closed), không được
      // "thành công với nội dung rỗng".
      final garbage = ZipSafetyGuard.cappedInflateChecked(
        <int>[0x41, 0x42, 0x43],
        maxBytes: 1024,
      );
      expect(garbage.isOk, isFalse);
    });
  });

  group('ZipCappedReader — trần áp TRONG lúc giải nén (HUB 26/12)', () {
    test('gói bình thường: đọc được phần chính, nội dung nguyên vẹn', () {
      final reader = ZipCappedReader.open(vietnameseRichDocx());
      expect(reader, isNotNull);
      final r = reader!.read('word/document.xml');
      expect(r.status, ZipReadStatus.ok, reason: '$r');
      expect(utf8.decode(r.bytes), contains('Thử nghiệm Đọc Word'));
      expect(r.producedBytes, r.bytes.length);
    });

    test('khai nhỏ 1 KiB / dữ liệu 8 MiB: guard nói ok, reader cắt ở trần', () {
      final bytes = lyingSizeDocx(declaredUncompressed: 1024, megabytes: 8);
      // Chứng minh soi bảng mục lục KHÔNG đủ — đúng điều HUB nói.
      final report = ZipSafetyGuard.inspect(bytes);
      expect(report.verdict, ZipSafetyVerdict.ok, reason: '$report');

      final reader = ZipCappedReader.open(bytes);
      expect(reader, isNotNull);
      final r = reader!.read('word/document.xml');
      expect(r.status, ZipReadStatus.tooLarge, reason: '$r');
      expect(r.bytes, isEmpty);
      // Trần hiệu dụng là con số khai báo (1 KiB) ⇒ không thể cấp phát 8 MiB.
      expect(r.producedBytes, lessThanOrEqualTo(1024 + 64 * 1024));
      expect(r.declaredBytes, 1024);
      expect(r.detail, contains('đã dừng giữa dòng'));
    });

    test('mục khai báo 1 GiB: từ chối theo khai báo, chưa giải nén byte nào', () {
      final reader = ZipCappedReader.open(vietnameseRichDocx());
      final fake = ZipCappedReader.open(fakeDeclaredSizeDocx());
      expect(reader, isNotNull);
      expect(fake, isNotNull);
      final r = fake!.read('word/document.xml');
      expect(r.status, ZipReadStatus.tooLarge, reason: '$r');
      expect(r.producedBytes, 0, reason: 'phải từ chối trước khi inflate');
    });

    test('mục không tồn tại → missing; ZIP không có bảng mục lục → null', () {
      final reader = ZipCappedReader.open(vietnameseRichDocx())!;
      expect(reader.read('word/khong-co.xml').status, ZipReadStatus.missing);
      // 40 byte rác: không có EOCD ⇒ không mở được (nơi gọi fail-closed).
      expect(
        ZipCappedReader.open(List<int>.filled(40, 0x41)),
        isNull,
      );
    });

    test('ảnh khai nhỏ 512 B / dữ liệu 4 MiB: trần ảnh cắt trong inflate', () {
      final bytes = lyingSizeImageDocx(declaredUncompressed: 512, megabytes: 4);
      expect(ZipSafetyGuard.inspect(bytes).verdict, ZipSafetyVerdict.ok);
      final reader = ZipCappedReader.open(bytes)!;
      final r = reader.read('word/media/image1.png', maxBytes: 32 * 1024 * 1024);
      expect(r.status, ZipReadStatus.tooLarge, reason: '$r');
      expect(r.bytes, isEmpty);
      expect(r.producedBytes, lessThanOrEqualTo(512 + 64 * 1024));
    });
  });

  group('DocxRichParser — metadata giả nhỏ, không cấp phát quá trần', () {
    test('document.xml khai 1 KiB / 8 MiB → DocxException, chạy nhanh', () {
      final bytes = lyingSizeDocx(declaredUncompressed: 1024, megabytes: 8);
      final sw = Stopwatch()..start();
      expect(
        () => DocxRichParser.parse(bytes),
        throwsA(
          isA<DocxException>().having((e) => e.issue, 'issue', DocxIssue.tooLarge),
        ),
      );
      sw.stop();
      expect(sw.elapsedMilliseconds, lessThan(1500));
    });

    test('ảnh khai 512 B / 4 MiB → bỏ ảnh, chữ trước/sau vẫn còn', () {
      final bytes = lyingSizeImageDocx(declaredUncompressed: 512, megabytes: 4);
      final sw = Stopwatch()..start();
      final doc = DocxRichParser.parse(bytes);
      sw.stop();
      expect(doc.imageCount, 0, reason: 'ảnh vượt trần phải bị bỏ');
      expect(doc.plainText, contains('Trước ảnh'));
      expect(doc.plainText, contains('Sau ảnh'));
      expect(sw.elapsedMilliseconds, lessThan(2000));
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

    test('metadata giả NHỎ (1 KiB khai / 8 MiB thật) → null', () {
      expect(TextSourceLoader.docxToPlainText(lyingSizeDocx()), isNull);
    });

    test('gói bình thường vẫn ra chữ (không chặn nhầm)', () {
      final text = TextSourceLoader.docxToPlainText(vietnameseRichDocx());
      expect(text, isNotNull);
      expect(text, contains('Thử nghiệm Đọc Word'));
    });
  });

  group('Ảnh: trần PIXEL trước khi decode (HUB rà 27/12)', () {
    test('ImageProbe đọc kích thước pixel của PNG/JPEG/GIF/BMP/WebP', () {
      expect(ImageProbe.detect(pngHeaderOnly(width: 640, height: 480))?.pixels,
          640 * 480);
      // JPEG: SOI + SOF0 (rộng/cao big-endian).
      final jpeg = <int>[
        0xFF, 0xD8, // SOI
        0xFF, 0xE0, 0x00, 0x04, 0x00, 0x00, // APP0 rỗng
        0xFF, 0xC0, 0x00, 0x11, 0x08, // SOF0, len, precision
        0x00, 0x64, 0x00, 0xC8, // height 100, width 200
        0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
      ];
      final jpegSize = ImageProbe.detect(jpeg);
      expect(jpegSize?.width, 200);
      expect(jpegSize?.height, 100);
      // GIF: rộng/cao little-endian.
      final gif = <int>[
        ...'GIF89a'.codeUnits, 0x20, 0x00, 0x10, 0x00,
        ...List<int>.filled(16, 0x00),
      ];
      expect(ImageProbe.detect(gif)?.pixels, 32 * 16);
      // BMP.
      final bmp = <int>[
        ...'BM'.codeUnits, ...List<int>.filled(16, 0x00),
        0x40, 0x00, 0x00, 0x00, // width 64
        0x20, 0x00, 0x00, 0x00, // height 32
        ...List<int>.filled(8, 0x00),
      ];
      expect(ImageProbe.detect(bmp)?.pixels, 64 * 32);
      // WebP (VP8X): RIFF + size + 'WEBP' + 'VP8X' + size(4) + cờ/dự trữ(4)
      // + rộng-1 (3 byte) + cao-1 (3 byte).
      final webp = <int>[
        ...'RIFF'.codeUnits, 0, 0, 0, 0, ...'WEBP'.codeUnits,
        ...'VP8X'.codeUnits, 0, 0, 0, 0,
        0, 0, 0, 0, // cờ + 3 byte dự trữ
        0x3F, 0x00, 0x00, // width-1 = 63 ⇒ 64
        0x2F, 0x00, 0x00, // height-1 = 47 ⇒ 48
      ];
      expect(ImageProbe.detect(webp)?.pixels, 64 * 48);
      // Rác ⇒ null (không đoán).
      expect(ImageProbe.detect(List<int>.filled(64, 0x41)), isNull);
    });

    test('ảnh khai 60000×60000 trong tệp vài chục byte → tooManyPixels', () {
      final bytes = pngHeaderOnly(width: 60000, height: 60000);
      expect(bytes.length, lessThan(200), reason: 'tệp bé, pixel khổng lồ');
      final budget = ImagePixelBudget();
      final report = budget.accept(Uint8List.fromList(bytes));
      expect(report.verdict, ImageSafetyVerdict.tooManyPixels, reason: '$report');
      expect(report.size?.pixels, 3600000000);
      expect(budget.acceptedCount, 0);
    });

    test('ngân sách CỘNG DỒN của tài liệu chặn ảnh thứ hai', () {
      final budget = ImagePixelBudget(
        limits: const ImageSafetyLimits(
          maxPixelsPerImage: 1000000,
          maxDocumentPixels: 100,
        ),
      );
      final img = Uint8List.fromList(pngHeaderOnly(width: 8, height: 8)); // 64
      expect(budget.accept(img).isOk, isTrue);
      final second = budget.accept(img);
      expect(second.verdict, ImageSafetyVerdict.documentBudgetExceeded,
          reason: '$second');
      expect(budget.usedPixels, 64);
      expect(budget.acceptedCount, 1);
      expect(budget.rejectedCount, 1);
    });

    test('parser: ảnh pixel khổng lồ bị bỏ + CÓ cảnh báo, chữ vẫn còn', () {
      final doc = DocxRichParser.parse(hugePixelImageDocx());
      expect(doc.imageCount, 0);
      expect(doc.plainText, contains('Trước ảnh'));
      expect(doc.plainText, contains('Sau ảnh'));
      expect(
        doc.warnings.any((w) => w.contains('tooManyPixels')),
        isTrue,
        reason: '${doc.warnings}',
      );
    });

    test('parser: ảnh 1×1 hợp lệ vẫn được giữ, có kích thước pixel', () {
      final doc = DocxRichParser.parse(tinyPixelImageDocx());
      expect(doc.imageCount, 1);
      expect(doc.warnings, isEmpty, reason: '${doc.warnings}');
      final image = doc.blocks.whereType<DocxImage>().single;
      expect(image.pixelWidth, 1);
      expect(image.pixelHeight, 1);
    });
  });

  group('Số đo trên BỘ MẪU CHUNG (cho bảng so sánh backend — HUB 02/01/2027)', () {
    // HUB yêu cầu chọn phương án SAU KHI đo trên cùng tài liệu mẫu. Test này
    // giữ bộ mẫu CỐ ĐỊNH và in một dòng máy đọc được cho từng mẫu:
    //   DOCX_METRIC sample=<tên> file_bytes=… parse_ms=… blocks=… chars=…
    //               images=… image_bytes=… warnings=…
    // Cùng bộ mẫu này phải dùng lại khi đo backend khác (gói ngoài) trên máy
    // thật — nếu không, số liệu không so sánh được.
    Map<String, List<int>> samples() => <String, List<int>>{
          'van_ban_viet_nhieu_dinh_dang': vietnameseRichDocx(),
          'nghiep_vu_hoc_bang_anh_header': tableImageHeaderDocx(),
          'tai_lieu_lon_400_doan': complexDocx(),
        };

    test('mỗi mẫu: parse được, in số đo, không vượt ngân sách thời gian', () {
      for (final entry in samples().entries) {
        final bytes = entry.value;
        final sw = Stopwatch()..start();
        final doc = DocxRichParser.parse(bytes);
        sw.stop();

        var imageBytes = 0;
        for (final block in doc.blocks) {
          if (block is DocxImage) imageBytes += block.bytes.length;
        }
        final chars = doc.plainText.length;

        // ignore: avoid_print
        print(
          'DOCX_METRIC sample=${entry.key} file_bytes=${bytes.length} '
          'parse_ms=${sw.elapsedMilliseconds} blocks=${doc.blocks.length} '
          'chars=$chars images=${doc.imageCount} image_bytes=$imageBytes '
          'warnings=${doc.warnings.length}',
        );

        expect(chars, greaterThan(0), reason: 'mẫu ${entry.key} không ra chữ');
        // Ngân sách rộng cho CI chậm; máy thật phải đo lại (xem báo cáo §16).
        expect(sw.elapsedMilliseconds, lessThan(5000),
            reason: 'mẫu ${entry.key} parse quá 5 s trong CI');
      }
    });

    test('bộ mẫu chung có đủ 3 loại ca để so sánh', () {
      final names = samples().keys.toList();
      expect(names.length, 3);
      expect(names, contains('nghiep_vu_hoc_bang_anh_header'));
    });
  });

  group('Bảng mục lục không dùng được → fail-closed (HUB rà 27/12)', () {
    test('ZIP streaming thật (không có mục lục): đường dự phòng vẫn có trần', () {
      final bytes = streamingDocx();
      expect(ZipSafetyGuard.inspect(bytes).verdict, ZipSafetyVerdict.unverified);
      expect(ZipCappedReader.open(bytes), isNull);
      // Dự phòng quét local header vẫn đọc được tệp thường…
      final text = TextSourceLoader.docxToPlainText(bytes);
      expect(text, isNotNull);
      expect(text, contains('Thử nghiệm Đọc Word'));
    });

    test('streaming mà local header khai nhỏ (1 KiB/8 MiB) → null', () {
      expect(
        TextSourceLoader.docxToPlainText(streamingLyingSizeDocx()),
        isNull,
        reason: 'đường dự phòng phải đối chiếu khai báo, không nhận 8 MiB',
      );
    });

    test('ZIP64 → TỪ CHỐI, không rơi xuống quét local header', () {
      final bytes = zip64Docx();
      expect(TextSourceLoader.docxToPlainText(bytes), isNull);
      expect(
        () => DocxRichParser.parse(bytes),
        throwsA(isA<DocxException>()),
      );
    });

    test('mục mã hoá → corrupt ở reader, null ở loader, ném ở parser', () {
      final bytes = encryptedEntryDocx();
      final reader = ZipCappedReader.open(bytes);
      expect(reader, isNotNull);
      final r = reader!.read('word/document.xml');
      expect(r.status, ZipReadStatus.corrupt, reason: '$r');
      expect(r.bytes, isEmpty);
      expect(TextSourceLoader.docxToPlainText(bytes), isNull);
      expect(
        () => DocxRichParser.parse(bytes),
        throwsA(isA<DocxException>()),
      );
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
      'mở tệp ảnh pixel khổng lồ → cảnh báo, chữ vẫn hiện, không văng',
      (tester) async {
        final f = File('${tempDir.path}/pixel.docx');
        await tester.runAsync(
          () => f.writeAsBytes(hugePixelImageDocx(), flush: true),
        );
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('vi'),
            home: DocxReaderScreen(filePath: f.path),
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
        expect(tester.any(spinner), isFalse);
        expect(
          find.text(
            'Một phần nội dung (ảnh hoặc phần phụ) quá lớn nên '
            'được bỏ qua để mở an toàn.',
          ),
          findsOneWidget,
        );
        // Màn đọc vẫn dựng nội dung (không trắng, không văng) dù đã bỏ ảnh.
        expect(find.byType(DocxDocumentView), findsOneWidget);
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );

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
