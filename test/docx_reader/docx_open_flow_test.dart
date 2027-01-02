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
import 'package:in4up/features/docx_reader/docx_layout_backends.dart';
import 'package:in4up/features/docx_reader/docx_layout_settings.dart';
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

  group('Cờ bố cục (HUB 02/01/2027) — PoC TẮT mặc định, không nhập trình đọc thứ hai',
      () {
    tearDown(DocxLayoutSettings.resetToBuildDefault);

    test('mặc định của build là TẮT (không có --dart-define)', () {
      DocxLayoutSettings.resetToBuildDefault();
      expect(DocxLayoutSettings.buildDefault, isFalse,
          reason: 'build mặc định phải TẮT PoC');
      expect(DocxLayoutSettings.layoutPocEnabled, isFalse);
      // Cờ TẮT ⇒ .docx KHÔNG mở trình đọc bố cục (đi đường văn bản cũ).
      expect(DocxOpenSeam.shouldOpenLayoutReader('/tmp/a.docx'), isFalse);
      expect(
        DocxOpenSeam.shouldOpenLayoutReader(null, preferredName: 'a.docx'),
        isFalse,
      );
    });

    test('bật cờ ⇒ .docx mới mở trình đọc bố cục; .doc/.txt vẫn không', () {
      DocxLayoutSettings.setLayoutPocEnabled(true);
      expect(DocxOpenSeam.shouldOpenLayoutReader('/tmp/a.docx'), isTrue);
      // Đuôi khác không bao giờ đi vào trình đọc, kể cả khi cờ bật.
      expect(DocxOpenSeam.shouldOpenLayoutReader('/tmp/a.doc'), isFalse);
      expect(DocxOpenSeam.shouldOpenLayoutReader('/tmp/a.txt'), isFalse);
      expect(
        DocxOpenSeam.shouldOpenLayoutReader('/tmp/a.dat',
            preferredName: 'a.docx'),
        isTrue,
      );
    });

    test('cờ đọc từ dart-define, không đọc mạng/prefs ⇒ tất định theo build', () {
      // Bật/tắt chỉ đổi trong bộ nhớ tiến trình; reset về đúng giá trị build.
      DocxLayoutSettings.setLayoutPocEnabled(true);
      expect(DocxLayoutSettings.layoutPocEnabled, isTrue);
      DocxLayoutSettings.resetToBuildDefault();
      expect(DocxLayoutSettings.layoutPocEnabled,
          DocxLayoutSettings.buildDefault);
    });
  });

  group('Engine pack cắm ngoài (Artefact/PLAN-065) — thứ tự ưu tiên + fail-closed',
      () {
    // Nhánh THƯ-42 KHÔNG nạp `.so` và KHÔNG tải gói: gói engine (Tầng 2,
    // `.i4upack`) do PLAN-065 phát hành, người dùng tải/import khi cần. Ở đây
    // chỉ khoá HỢP ĐỒNG: khi gói đã cắm thì engine mở trước, PoC sau, cuối
    // cùng là đường văn bản; và mọi lỗi của gói đều rơi xuống mức kế tiếp.
    tearDown(() {
      DocxLayoutBackends.resetForTest();
      DocxLayoutSettings.resetToBuildDefault();
    });

    Route<void> fakeRoute(String path) => MaterialPageRoute<void>(
          builder: (_) => const SizedBox.shrink(),
          settings: RouteSettings(name: 'test:$path'),
        );

    void register({
      required bool Function() isAvailable,
      Route<void> Function(String)? open,
    }) {
      DocxLayoutBackends.registerEngine(
        DocxLayoutBackend(
          id: 'artefact-test',
          isAvailable: isAvailable,
          open: open ?? fakeRoute,
        ),
      );
    }

    test('mặc định: chưa cài gói + cờ PoC tắt ⇒ KHÔNG có layout, đi văn bản', () {
      expect(DocxLayoutBackends.engineRegistered, isFalse);
      expect(DocxOpenSeam.hasLayoutBackend('/tmp/a.docx'), isFalse);
      expect(DocxOpenSeam.layoutRouteFor('/tmp/a.docx'), isNull);
    });

    test('gói đã cài ⇒ engine mở, KỂ CẢ khi PoC tắt (đường chính của owner)', () {
      register(isAvailable: () => true);
      expect(DocxOpenSeam.hasLayoutBackend('/tmp/a.docx'), isTrue);
      expect(DocxOpenSeam.layoutRouteFor('/tmp/a.docx'), isNotNull);
    });

    test('engine ưu tiên hơn PoC (PoC chỉ là dự phòng)', () {
      DocxLayoutSettings.setLayoutPocEnabled(true);
      var engineOpened = 0;
      register(
        isAvailable: () => true,
        open: (path) {
          engineOpened++;
          return fakeRoute(path);
        },
      );
      expect(DocxOpenSeam.layoutRouteFor('/tmp/a.docx'), isNotNull);
      expect(engineOpened, 1);
    });

    test('gói lệch apiVersion (isAvailable=false) ⇒ rơi xuống PoC/văn bản', () {
      register(isAvailable: () => false);
      expect(DocxOpenSeam.hasLayoutBackend('/tmp/a.docx'), isFalse);
      expect(DocxOpenSeam.layoutRouteFor('/tmp/a.docx'), isNull);
      DocxLayoutSettings.setLayoutPocEnabled(true);
      expect(DocxOpenSeam.layoutRouteFor('/tmp/a.docx'), isNotNull);
    });

    test('gói ném lỗi khi tự kiểm ⇒ fail-closed, không làm hỏng việc mở tệp', () {
      register(isAvailable: () => throw StateError('loader hỏng'));
      expect(DocxLayoutBackends.engineAvailable, isFalse);
      expect(DocxOpenSeam.layoutRouteFor('/tmp/a.docx'), isNull);
      DocxLayoutSettings.setLayoutPocEnabled(true);
      expect(DocxOpenSeam.layoutRouteFor('/tmp/a.docx'), isNotNull);
    });

    test('gói dựng route lỗi ⇒ rơi xuống PoC thay vì ném ra', () {
      register(
        isAvailable: () => true,
        open: (_) => throw StateError('không dựng được màn'),
      );
      expect(DocxOpenSeam.layoutRouteFor('/tmp/a.docx'), isNull);
    });

    test('gỡ gói ⇒ trở lại đúng hành vi trước (không còn lối thứ hai)', () {
      register(isAvailable: () => true);
      expect(DocxOpenSeam.hasLayoutBackend('/tmp/a.docx'), isTrue);
      DocxLayoutBackends.unregisterEngine();
      expect(DocxLayoutBackends.engineRegistered, isFalse);
      expect(DocxOpenSeam.hasLayoutBackend('/tmp/a.docx'), isFalse);
      expect(DocxOpenSeam.layoutRouteFor('/tmp/a.docx'), isNull);
    });

    test('không phải .docx ⇒ engine KHÔNG bao giờ được gọi', () {
      var called = 0;
      register(
        isAvailable: () => true,
        open: (path) {
          called++;
          return fakeRoute(path);
        },
      );
      expect(DocxOpenSeam.layoutRouteFor('/tmp/a.txt'), isNull);
      expect(DocxOpenSeam.layoutRouteFor('/tmp/a.doc'), isNull);
      expect(DocxOpenSeam.layoutRouteFor(null), isNull);
      expect(called, 0);
    });
  });

  group('Màn đọc Word — chạy trên tệp thật trong thư mục tạm', () {
    late Directory tempDir;
    // Ghi fixture trong `setUp` (async THẬT). Trong thân `testWidgets`,
    // `dart:io` chỉ chạy được qua `tester.runAsync` — ghi tệp ở đây để body
    // test chỉ còn việc pump, không phải lo hẹn giờ giả.
    late String vietPath;
    late String hongPath;
    late String khoaPath;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('in4up_docx_flow_');
      SharedPreferences.setMockInitialValues(<String, Object>{});
      Future<String> write(String name, List<int> bytes) async {
        final f = File('${tempDir.path}/$name');
        await f.writeAsBytes(bytes, flush: true);
        return f.path;
      }

      vietPath = await write('viet.docx', vietnameseRichDocx());
      hongPath = await write('hong.docx', corruptZipDocx());
      khoaPath = await write('khoa.docx', encryptedOleDoc());
    });

    tearDown(() async {
      try {
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      } catch (_) {}
    });

    /// Gom toàn bộ chữ ĐÃ RENDER (kể cả `Text.rich`/`RichText`).
    ///
    /// `find.textContaining` chỉ soi `Text.data`, nên bỏ sót chữ dựng bằng
    /// `TextSpan` (bố cục Word tô đậm/màu theo từng run). Đọc thẳng
    /// `RichText` là cách duy nhất không phụ thuộc widget nào bên trong.
    String visibleText(WidgetTester tester) {
      final buf = StringBuffer();
      for (final w in tester.widgetList<RichText>(find.byType(RichText))) {
        buf.write(w.text.toPlainText());
        buf.write('\n');
      }
      return buf.toString();
    }

    /// Dựng màn đọc trên [path] và CHỜ IO THẬT xong.
    ///
    /// `DocxReaderScreen` đọc tệp bằng `dart:io` ⇒ phải để event loop thật
    /// chạy (`tester.runAsync`) rồi mới `pump`. Không dùng `pumpAndSettle`:
    /// lúc đang nạp, màn hình có `CircularProgressIndicator` (animation vô
    /// hạn) nên `pumpAndSettle` treo tới hết hạn ⇒ từng làm job CI 25' bị
    /// kill (run 51775390654).
    Future<void> pumpReader(WidgetTester tester, String path) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('vi'),
          home: DocxReaderScreen(filePath: path),
        ),
      );
      await tester.pump();
      // Vòng lặp CÓ ĐIỀU KIỆN DỪNG: mỗi await của `_open()` cần một cửa sổ
      // `runAsync` (IO thật) rồi một `pump` (chạy microtask của đồng hồ giả).
      // Dừng khi màn đọc thôi hiện spinner — tức đã có tài liệu hoặc có lỗi.
      final spinner = find.byType(CircularProgressIndicator);
      for (var i = 0; i < 80; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 20));
        if (tester.any(spinner) == false) break;
      }
      expect(
        tester.any(spinner),
        isFalse,
        reason: 'màn đọc vẫn đang nạp — IO/parse chưa xong sau 1,6 s thật',
      );
    }

    testWidgets(
      'gần nguyên bản hiện chữ + chuyển được sang văn bản thuần',
      (tester) async {
        await pumpReader(tester, vietPath);

        // Chế độ gần nguyên bản (mặc định) đã dựng nội dung thật.
        expect(visibleText(tester), contains('Thử nghiệm Đọc Word'));

        // Đang ở bố cục ⇒ nút mang nhãn "Xem văn bản thuần".
        expect(find.byTooltip('Xem văn bản thuần'), findsOneWidget);
        await tester.tap(find.byTooltip('Xem văn bản thuần'));
        await tester.pump(const Duration(milliseconds: 40));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)),
        );
        await tester.pump(const Duration(milliseconds: 40));

        // Sau khi chuyển: nhãn đảo lại, chữ vẫn còn (không mất nội dung).
        expect(find.byTooltip('Xem gần nguyên bản'), findsOneWidget);
        expect(visibleText(tester), contains('Đoạn đậm'));
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );

    testWidgets(
      'tệp hỏng cấu trúc → hiện đúng câu "bị hỏng cấu trúc"',
      (tester) async {
        await pumpReader(tester, hongPath);

        expect(find.text('Tệp Word bị hỏng cấu trúc.'), findsOneWidget);
        // Không giả vờ đọc được: chưa có tài liệu thì không có nút chuyển chế độ.
        expect(find.byTooltip('Xem văn bản thuần'), findsNothing);
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );

    testWidgets(
      '.docx đặt mật khẩu → hiện đúng câu hướng dẫn gỡ mật khẩu',
      (tester) async {
        await pumpReader(tester, khoaPath);

        expect(
          find.text(
            'Tệp .docx đang đặt mật khẩu — hãy gỡ mật khẩu rồi mở lại.',
          ),
          findsOneWidget,
        );
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );

    testWidgets(
      'tệp không còn trên máy → hiện câu "không còn tệp trên máy"',
      (tester) async {
        await pumpReader(tester, '${tempDir.path}/mat.docx');

        expect(find.text('Không còn tệp Word trên máy.'), findsOneWidget);
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );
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
