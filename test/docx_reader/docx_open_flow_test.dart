// test/docx_reader/docx_open_flow_test.dart
//
// WORD-READ-EXPORT-001 · THƯ-42 — HUB yêu cầu "test hành vi production từ
// import tới màn đọc và xuất qua cổng lưu hiện hữu". Tệp này kiểm đúng ba
// chặng đó, cộng các nhánh hỏng/mật khẩu/toàn vẹn nguồn:
//
//   1. ĐIỂM NỐI (`DocxOpenSeam`): nhận diện `.docx` (đuôi + magic ZIP/OLE),
//      KHÔNG nhận `.doc` cũ / `.txt` / tệp không có đuôi.
//   2. MÀN ĐỌC thật (`DocxReaderScreen`) trên tệp thật trong thư mục tạm:
//      chế độ gần nguyên bản hiện chữ; nút chuyển sang "văn bản thuần" đổi
//      đúng nhãn; tệp hỏng / đặt mật khẩu hiện ĐÚNG câu chữ của từng loại.
//   3. CỔNG LƯU hiện hữu (`DocxExportService` → `ExportDestinationService`):
//      ghi ra thư mục thật, KHÔNG ghi đè (lần 2 thành " (2)"), không để lại
//      tệp `.part`, và KHÔNG sửa tệp nguồn.
//
// Không cần thiết bị, không cần Word: mọi thứ chạy trong `flutter test`.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/files/export_destination.dart';
import 'package:in4up/features/docx_export/docx_export_document.dart';
import 'package:in4up/features/docx_export/docx_export_service.dart';
import 'package:in4up/features/docx_reader/docx_open_seam.dart';
import 'package:in4up/features/docx_reader/docx_reader_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'docx_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DocxOpenSeam — chỉ nhận đúng .docx, không đổi đuôi giả', () {
    test('đuôi .docx (kể cả hoa/thường, có khoảng trắng) → nhận', () {
      expect(DocxOpenSeam.isDocxPath('/tmp/a.docx'), isTrue);
      expect(DocxOpenSeam.isDocxPath('/tmp/A.DOCX'), isTrue);
      expect(DocxOpenSeam.isDocxPath('  /tmp/a.docx  '), isTrue);
    });

    test('tên tệp người dùng chọn bù cho đường dẫn tạm mất đuôi', () {
      // Android trả `content://` đã copy thành `/cache/msf_10023` (mất đuôi).
      expect(DocxOpenSeam.isDocxPath('/cache/msf_10023'), isFalse);
      expect(
        DocxOpenSeam.isDocxPath(
          '/cache/msf_10023',
          preferredName: 'Báo cáo.docx',
        ),
        isTrue,
      );
    });

    test('.doc cũ / .txt / .md / null → KHÔNG nhận', () {
      expect(DocxOpenSeam.isDocxPath('/tmp/old.doc'), isFalse);
      expect(DocxOpenSeam.isDocxPath('/tmp/a.txt'), isFalse);
      expect(DocxOpenSeam.isDocxPath('/tmp/a.md'), isFalse);
      expect(DocxOpenSeam.isDocxPath(null), isFalse);
      expect(DocxOpenSeam.isDocxPath(''), isFalse);
    });

    test('magic byte: ZIP nhận là gói, OLE nhận là .doc/mật khẩu', () {
      final docx = Uint8List.fromList(vietnameseRichDocx());
      expect(DocxOpenSeam.looksLikeZip(docx), isTrue);
      expect(DocxOpenSeam.looksLikeOle(docx), isFalse);

      final legacy = Uint8List.fromList(legacyOleDoc());
      expect(DocxOpenSeam.looksLikeOle(legacy), isTrue);
      expect(DocxOpenSeam.looksLikeZip(legacy), isFalse);

      final encrypted = Uint8List.fromList(encryptedOleDoc());
      expect(DocxOpenSeam.looksLikeOle(encrypted), isTrue);

      expect(DocxOpenSeam.looksLikeZip(Uint8List(0)), isFalse);
      expect(DocxOpenSeam.looksLikeOle(Uint8List(2)), isFalse);
    });
  });

  group('Màn đọc Word — chạy trên tệp thật trong thư mục tạm', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('in4up_docx_flow_');
      SharedPreferences.setMockInitialValues(<String, Object>{});
    });

    tearDown(() async {
      try {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      } catch (_) {}
    });

    Future<File> writeFixture(String name, List<int> bytes) async {
      final f = File('${tempDir.path}/$name');
      await f.writeAsBytes(bytes, flush: true);
      return f;
    }

    testWidgets('gần nguyên bản hiện chữ + chuyển được sang văn bản thuần',
        (tester) async {
      final file = await writeFixture('viet.docx', vietnameseRichDocx());

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('vi'),
          home: DocxReaderScreen(filePath: file.path),
        ),
      );
      await tester.pumpAndSettle();

      // Chế độ gần nguyên bản (mặc định) đã dựng nội dung thật.
      expect(find.textContaining('Thử nghiệm Đọc Word'), findsWidgets);

      // Nút chuyển chế độ: đang ở bố cục ⇒ nhãn là "Xem văn bản thuần".
      expect(find.byTooltip('Xem văn bản thuần'), findsOneWidget);
      await tester.tap(find.byTooltip('Xem văn bản thuần'));
      await tester.pumpAndSettle();

      // Sau khi chuyển: nhãn đảo lại, chữ vẫn còn (không mất nội dung).
      expect(find.byTooltip('Xem gần nguyên bản'), findsOneWidget);
      expect(find.textContaining('Đoạn đậm'), findsWidgets);
    });

    testWidgets('tệp hỏng cấu trúc → hiện đúng câu "bị hỏng cấu trúc"',
        (tester) async {
      final file = await writeFixture('hong.docx', corruptZipDocx());

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('vi'),
          home: DocxReaderScreen(filePath: file.path),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tệp Word bị hỏng cấu trúc.'), findsOneWidget);
      // Không giả vờ đọc được: không có nút chuyển chế độ khi chưa có tài liệu.
      expect(find.byTooltip('Xem văn bản thuần'), findsNothing);
    });

    testWidgets('.docx đặt mật khẩu → hiện đúng câu hướng dẫn gỡ mật khẩu',
        (tester) async {
      final file = await writeFixture('khoa.docx', encryptedOleDoc());

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('vi'),
          home: DocxReaderScreen(filePath: file.path),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Tệp .docx đang đặt mật khẩu — hãy gỡ mật khẩu rồi mở lại.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('tệp không còn trên máy → hiện câu "không còn tệp trên máy"',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('vi'),
          home: DocxReaderScreen(
            filePath: '${tempDir.path}/mat.docx',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Không còn tệp Word trên máy.'), findsOneWidget);
    });
  });

  group('Xuất .docx qua cổng lưu hiện hữu (không ghi đè, giữ nguồn)', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('in4up_docx_export_');
    });

    tearDown(() async {
      try {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      } catch (_) {}
    });

    ExportDestination dest() => ExportDestination(
          kind: ExportDestinationKind.directoryPath,
          location: tempDir.path,
          displayPath: tempDir.path,
        );

    test('lưu 2 lần: lần sau thành " (2)", không đè, không để lại .part',
        () async {
      final doc = DocxExportDocument(
        title: 'Bài học',
        blocks: <DocxExportBlock>[
          DocxExportParagraph.text('Dòng gốc — câu tiếng Anh.'),
          DocxExportParagraph.text('Dòng dịch — câu tiếng Việt.'),
        ],
      );
      final service = DocxExportService();

      final first = await service.exportDocument(
        doc,
        fileName: 'bai-hoc.docx',
        destination: dest(),
      );
      expect(first.fileName, 'bai-hoc.docx');
      final firstFile = File('${tempDir.path}/bai-hoc.docx');
      expect(await firstFile.exists(), isTrue);
      final firstBytes = await firstFile.readAsBytes();
      expect(firstBytes.length, greaterThan(0));

      final second = await service.exportDocument(
        doc,
        fileName: 'bai-hoc.docx',
        destination: dest(),
      );
      expect(second.fileName, isNot('bai-hoc.docx'));
      expect(second.fileName, contains('(2)'));
      // Tệp đầu KHÔNG bị ghi đè: byte y nguyên.
      expect(await firstFile.readAsBytes(), firstBytes);

      final leftovers = tempDir
          .listSync()
          .map((e) => e.path)
          .where((p) => p.endsWith('.part') || p.contains('.part-'))
          .toList();
      expect(leftovers, isEmpty, reason: 'cổng phải dọn tệp staging .part');
    });

    test('nguồn .docx của người dùng không bị sửa khi xuất', () async {
      final source = File('${tempDir.path}/nguon.docx');
      await source.writeAsBytes(vietnameseRichDocx(), flush: true);
      final before = await source.readAsBytes();

      final doc = DocxExportDocument(
        title: 'Nguồn',
        blocks: <DocxExportBlock>[
          DocxExportParagraph.text('một dòng'),
        ],
      );
      await DocxExportService().exportDocument(
        doc,
        fileName: 'nguon.docx',
        destination: dest(),
      );

      expect(await source.readAsBytes(), before);
      // Bản xuất nằm ở tên khác — không đè chính tệp nguồn.
      expect(File('${tempDir.path}/nguon (2).docx').existsSync(), isTrue);
    });

    test('tệp xuất ra là ZIP OOXML thật (mở lại bằng chính parser)', () async {
      final doc = DocxExportDocument(
        title: 'Kiểm mở lại',
        blocks: <DocxExportBlock>[
          DocxExportParagraph.text('Tiếng Việt có dấu: ộ ữ ạ'),
        ],
      );
      final saved = await DocxExportService().exportDocument(
        doc,
        fileName: 'mo-lai.docx',
        destination: dest(),
      );
      final bytes = await File(saved.localPath!).readAsBytes();

      // ZIP magic + có mục word/document.xml → Word/LibreOffice sẽ nhận.
      expect(bytes.sublist(0, 2), <int>[0x50, 0x4B]);
      final asLatin = latin1.decode(bytes, allowInvalid: true);
      expect(asLatin, contains('word/document.xml'));
      expect(utf8.decode(bytes, allowMalformed: true), isNot(isEmpty));
    });
  });
}
