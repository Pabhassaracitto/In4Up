// test/epub_reader/epub_reader_flow_test.dart
//
// READER-EPUB-001 — Đi đúng đường người dùng đi: nút chọn tệp / «Mở bằng» →
// cổng nhập thật → màn đọc thật → đóng → mở lại từ «Đổi tài liệu».
//
// Chỉ hai thứ bị giả: hộp chọn tệp của hệ điều hành và thư mục tài liệu. Bộ nạp
// chạy tại chỗ (không isolate) vì `testWidgets` dùng đồng hồ giả.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/core/files/incoming_file_classifier.dart';
import 'package:in4up/core/files/incoming_file_router.dart';
import 'package:in4up/features/dictionary/services/dict_deep_link_router.dart';
import 'package:in4up/features/epub_reader/epub_models.dart';
import 'package:in4up/features/epub_reader/epub_reader_screen.dart';
import 'package:in4up/features/epub_reader/services/epub_incoming_opener.dart';
import 'package:in4up/features/epub_reader/services/epub_loader.dart';
import 'package:in4up/features/epub_reader/widgets/epub_chapter_view.dart';
import 'package:in4up/features/epub_reader/widgets/epub_open_messages.dart';
import 'package:in4up/l10n/app_localizations.dart';
import 'package:in4up/providers/text_provider.dart';
import 'package:in4up/screens/read_mode/models/recent_file.dart';
import 'package:in4up/screens/read_mode/services/recent_files_service.dart';
import 'package:in4up/screens/read_mode/services/unified_read_import_service.dart';
import 'package:in4up/screens/read_mode/widgets/quick_library_sheet.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'epub_fixture.dart';

const _homeKey = Key('epub-test-home');
const _pickerChannel = MethodChannel('miguelruivo.flutter.plugins.filepicker');
const _pathChannel = MethodChannel('plugins.flutter.io/path_provider');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late Directory dir;
  late Directory docs;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await RecentFilesService().clearAll();
    dir = Directory.systemTemp.createTempSync('epub_flow_');
    docs = Directory('${dir.path}/docs')..createSync();
    messenger.setMockMethodCallHandler(_pathChannel, (_) async => docs.path);
    EpubLoader.instance = const EpubLoader(inBackground: false);
  });

  tearDown(() {
    messenger
      ..setMockMethodCallHandler(_pathChannel, null)
      ..setMockMethodCallHandler(_pickerChannel, null);
    EpubLoader.instance = const EpubLoader();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  Future<void> pumpApp(
    WidgetTester tester, {
    GlobalKey<NavigatorState>? navigatorKey,
    Widget home = const Scaffold(body: SizedBox.expand(key: _homeKey)),
  }) async {
    tester.view
      ..physicalSize = const Size(900, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<TextProvider>(
        create: (_) => TextProvider(),
        child: MaterialApp(
          navigatorKey: navigatorKey,
          theme: ThemeData.dark(),
          locale: const Locale('vi'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: home,
        ),
      ),
    );
    await tester.pump();
  }

  /// Xen kẽ thời gian thật (giải mã ảnh, đọc đĩa) với khung hình giả.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Bấm nút chọn tệp và chọn [file] trong hộp chọn giả.
  Future<bool> pick(WidgetTester tester, File file, {String? name}) async {
    messenger.setMockMethodCallHandler(_pickerChannel, (call) async {
      expect(call.method, 'custom');
      final arguments = call.arguments as Map<Object?, Object?>;
      expect(arguments['allowedExtensions'], contains('epub'));
      return <Map<String, Object?>>[
        <String, Object?>{
          'path': file.path,
          'name': name ?? file.uri.pathSegments.last,
          'size': file.lengthSync(),
        },
      ];
    });
    final context = tester.element(find.byKey(_homeKey));
    final ok = await tester.runAsync(
      () => UnifiedReadImportService.instance.pickAndImportDocument(context),
    );
    await settle(tester);
    return ok ?? false;
  }

  Finder paragraph(int n) => find.textContaining('Đoạn số $n của chương hai');

  Future<void> openReader(WidgetTester tester) async {
    final file = writeEpub(dir, 'sach.epub', sampleBookItems());
    await pumpApp(tester, home: EpubReaderScreen(epubPath: file.path));
    await settle(tester);
  }

  testWidgets('chọn tệp → đọc được chữ Việt và ảnh, không chạy mã, không tải mạng',
      (tester) async {
    final file = writeEpub(dir, 'sach.epub', sampleBookItems());
    final before = file.readAsBytesSync();
    await pumpApp(tester);

    expect(await pick(tester, file, name: 'Sách của tôi.epub'), isTrue);

    expect(find.byType(EpubReaderScreen), findsOneWidget);
    expect(find.text(kSampleTitle), findsOneWidget);
    expect(find.text('Khởi đầu'), findsOneWidget);
    expect(
      find.text('Người đọc mở trang sách, chậm rãi và thảnh thơi.'),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is Image && w.semanticLabel == 'Hình minh hoạ',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Không hiển thị được ảnh này. Ảnh trên mạng'),
      findsOneWidget,
    );
    expect(find.textContaining('MÃ CHẠY'), findsNothing);

    final recent = (await RecentFilesService().getAll()).single;
    expect(recent.type, RecentFileType.localEpub);
    expect(recent.title, kSampleTitle);
    expect(recent.localPath, endsWith('/in4up_epubs/Sách của tôi.epub'));
    expect(file.readAsBytesSync(), before, reason: 'Tệp gốc giữ nguyên');
    expect(tester.takeException(), isNull);
  });

  testWidgets('chuyển chương bằng nút cuối trang và thanh dưới', (tester) async {
    await openReader(tester);

    await tester.tap(find.text('Chương sau'));
    await settle(tester);
    expect(find.text('Đường dài'), findsOneWidget);
    expect(find.textContaining('2/3'), findsOneWidget);

    await tester.tap(find.byTooltip('Chương sau'));
    await settle(tester);
    expect(find.text('Hết sách mẫu.'), findsOneWidget);
    expect(find.text('Đã đọc xong'), findsOneWidget);
    expect(find.textContaining('3/3 · 100%'), findsOneWidget);

    await tester.tap(find.byTooltip('Chương trước'));
    await settle(tester);
    expect(find.text('Đường dài'), findsOneWidget);
  });

  testWidgets('mục lục nhảy đúng đoạn; đóng rồi mở lại từ «Đổi tài liệu» về đúng chỗ',
      (tester) async {
    await pumpApp(tester);
    await pick(tester, writeEpub(dir, 'sach.epub', sampleBookItems()));

    await tester.tap(find.byTooltip('Mục lục'));
    await settle(tester);
    expect(find.text('Chương ba: Kết'), findsOneWidget);
    await tester.tap(find.text('Đoạn bốn mươi'));
    await settle(tester);
    expect(paragraph(1), findsNothing);
    expect(tester.getTopLeft(paragraph(40)).dy, inInclusiveRange(56, 100));

    await tester.drag(find.byType(EpubChapterView), const Offset(0, -250));
    await settle(tester);
    final before = tester.getTopLeft(paragraph(46)).dy;

    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(find.byType(EpubReaderScreen), findsNothing);

    // Danh sách «Gần đây» đọc lại từ đĩa như sau khi khởi động lại app.
    final home = tester.element(find.byKey(_homeKey));
    QuickLibrarySheet.show(home);
    await settle(tester);
    expect(find.textContaining('%'), findsWidgets);
    await tester.tap(find.text(kSampleTitle));
    await settle(tester);

    expect(find.byType(EpubReaderScreen), findsOneWidget);
    expect(tester.getTopLeft(paragraph(46)).dy, closeTo(before, 2));
  });

  testWidgets('liên kết trong sách có đường quay lại', (tester) async {
    await openReader(tester);
    final link = find.text('Xem đoạn bốn mươi hoặc trang ngoài.');
    // Phông thử rộng đúng cỡ chữ: chạm vào chữ thứ mười.
    await tester.tapAt(tester.getTopLeft(link) + const Offset(9.5 * 17, 14));
    await settle(tester);
    expect(paragraph(40), findsOneWidget);

    await tester.tap(find.text('Quay lại'));
    await settle(tester);
    expect(link, findsOneWidget);
  });

  testWidgets('đổi cỡ chữ giữ nguyên chỗ đang đọc', (tester) async {
    await openReader(tester);
    double size() => tester
        .widget<Text>(
          find.text('Người đọc mở trang sách, chậm rãi và thảnh thơi.'),
        )
        .style!
        .fontSize!;
    final before = size();

    await tester.tap(find.byTooltip('Cỡ chữ'));
    await settle(tester);
    await tester.tap(find.byTooltip('Tăng cỡ chữ'));
    await settle(tester);
    expect(find.text('110%'), findsOneWidget);
    expect(size(), closeTo(before * 1.1, 0.01));
  });

  for (final (label, isLookup) in <(String, bool)>[
    ('Tra từ điển', true),
    ('Lưu từ', false),
  ]) {
    testWidgets('chọn chữ rồi «$label» nhận đúng chữ đã chọn', (tester) async {
      final looked = <String>[];
      final saved = <String>[];
      await pumpApp(
        tester,
        home: Scaffold(
          body: EpubChapterView(
            content: const EpubChapterContent(
              blocks: <EpubBlock>[
                EpubTextBlock(
                  kind: EpubTextKind.paragraph,
                  runs: <EpubTextRun>[EpubTextRun('Sách mở ra')],
                ),
              ],
              anchors: <String, int>{},
            ),
            initialBlock: 0,
            initialAlignment: 0,
            textScale: 1,
            loadImage: (_) async => kSamplePng,
            onPosition: (_, __, ___) {},
            onLink: (_) {},
            onLookup: looked.add,
            onSave: saved.add,
          ),
        ),
      );
      await settle(tester);

      await tester.longPressAt(
        tester.getTopLeft(find.text('Sách mở ra')) + const Offset(20, 14),
      );
      await settle(tester);
      await tester.tap(find.text(label));
      await settle(tester);
      expect(looked, isLookup ? <String>['Sách'] : isEmpty);
      expect(saved, isLookup ? isEmpty : <String>['Sách']);
    });
  }

  testWidgets('sách xấu: báo lý do, không mở màn đọc, không để lại bản sao',
      (tester) async {
    await pumpApp(tester);
    final context = tester.element(find.byKey(_homeKey));

    Future<void> expectRejected(String name, List<int> bytes, EpubIssue issue) async {
      final file = File('${dir.path}/$name')..writeAsBytesSync(bytes);
      expect(await pick(tester, file), isFalse);
      expect(find.text(epubIssueMessage(context, issue)), findsOneWidget);
      expect(find.byType(EpubReaderScreen), findsNothing);
      expect(Directory('${docs.path}/in4up_epubs').existsSync(), isFalse);
      expect(file.readAsBytesSync(), bytes);
      ScaffoldMessenger.of(context).clearSnackBars();
      await settle(tester);
    }

    final whole = buildZip(sampleBookItems());
    await expectRejected(
      'hong.epub',
      whole.sublist(0, whole.length - 40),
      EpubIssue.corrupt,
    );
    await expectRejected(
      'nguy-hiem.epub',
      buildZip(<ZipItem>[
        ...sampleBookItems(),
        ZipItem.text('../../thoat.xhtml', 'x'),
      ]),
      EpubIssue.unsafePath,
    );
    await expectRejected(
      'co-khoa.epub',
      buildZip(<ZipItem>[
        ...sampleBookItems(),
        ZipItem.text('META-INF/license.lcpl', '{}'),
      ]),
      EpubIssue.drmProtected,
    );
    expect(await RecentFilesService().getAll(), isEmpty);
  });

  testWidgets('hệ điều hành từ chối quyền chọn tệp: có câu báo', (tester) async {
    await pumpApp(tester);
    messenger.setMockMethodCallHandler(_pickerChannel, (_) async {
      throw PlatformException(code: 'read_external_storage_denied');
    });
    final context = tester.element(find.byKey(_homeKey));
    final ok = await tester.runAsync(
      () => UnifiedReadImportService.instance.pickAndImportDocument(context),
    );
    await settle(tester);
    expect(ok, isFalse);
    expect(find.text('Không mở được trình chọn tệp'), findsOneWidget);
  });

  testWidgets('sách đã mất khỏi máy: màn đọc báo rõ và cho thử lại',
      (tester) async {
    final file = File('${dir.path}/sau.epub');
    await pumpApp(tester, home: EpubReaderScreen(epubPath: file.path));
    await settle(tester);
    expect(
      find.text('Không còn file EPUB trên máy. Thêm lại từ Thiết bị.'),
      findsOneWidget,
    );

    writeEpub(dir, 'sau.epub', sampleBookItems());
    await tester.tap(find.text('Thử lại'));
    await settle(tester);
    expect(find.text('Khởi đầu'), findsOneWidget);
  });

  testWidgets('«Mở bằng In4Up» đi cùng cổng nhập và mở màn đọc', (tester) async {
    await pumpApp(
      tester,
      navigatorKey: DictDeepLinkRouter.instance.navigatorKey,
    );
    final staging = Directory('${dir.path}/in4up_incoming')..createSync();
    final file = writeEpub(staging, 'tam', sampleBookItems());
    final router = IncomingFileRouter(appDocumentsDirProvider: () async => docs)
      ..epubOpener = openIncomingEpub;
    await tester.runAsync(() async {
      await router.attachHost(_ReadyHost());
      await router.enqueue(
        IncomingFilePayload(
          localPath: file.path,
          displayName: 'Sách gửi tới',
          mimeType: 'application/epub+zip',
          source: 'android_send',
        ),
      );
    });
    await settle(tester);

    expect(find.byType(EpubReaderScreen), findsOneWidget);
    expect(find.text('Khởi đầu'), findsOneWidget);
    expect(file.existsSync(), isFalse, reason: 'Bản tạm đã được dọn');
    expect(
      File('${docs.path}/in4up_epubs/Sách gửi tới.epub').existsSync(),
      isTrue,
    );
  });

  testWidgets('mỗi lý do có một câu báo riêng', (tester) async {
    await pumpApp(tester);
    final context = tester.element(find.byKey(_homeKey));
    final messages = <String>{
      for (final issue in EpubIssue.values) epubIssueMessage(context, issue),
    };
    expect(messages, hasLength(EpubIssue.values.length));
  });
}

class _ReadyHost implements IncomingFileOpenHost {
  @override
  bool get isReady => true;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      fail('EPUB không được đi qua ${invocation.memberName}');
}
