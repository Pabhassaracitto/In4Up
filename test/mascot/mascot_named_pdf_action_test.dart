import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/mascot/mascot_named_pdf_action.dart';
import 'package:in4up/features/mascot/mascot_pdf_request.dart';
import 'package:in4up/features/mascot/shell_action_hub.dart';
import 'package:in4up/features/pdf_reader/services/pdf_initial_page.dart';
import 'package:in4up/screens/read_mode/models/recent_file.dart';

void main() {
  test(
    'anchored named grammar keeps title as data and human page one-based',
    () {
      final request = MascotPdfRequest.parse(
        'Mở PDF "Kinh Pháp Cú" trang 25!',
      )!;
      expect(request.title, 'Kinh Pháp Cú');
      expect(request.pageNumber, 25);
      expect(
        MascotPdfRequest.parse('open PDF "Book.pdf" page 1')!.pageNumber,
        1,
      );
      expect(MascotPdfRequest.parse('mo pdf "Book"')!.pageNumber, isNull);
      expect(
        MascotPdfRequest.parse('open pdf "pause audio"')!.title,
        'pause audio',
      );
      for (final text in [
        'đừng mở PDF "Book"',
        'do not open PDF "Book"',
        'how to open pdf "Book"',
        'open pdf "Book"?',
        'open pdf "Book" and play',
        'open pdf "Book" page 0',
        'open pdf "Book" page -1',
        'open pdf "Book" page 1.5',
        'open pdf "Book" page 999999',
        'open pdf "../book.pdf"',
        'open pdf "/tmp/book.pdf"',
        'open pdf "https://host/book.pdf"',
        'open pdf Book',
        'open\npdf "Book"',
        'trang 25',
        'open pdf "Book\nname"',
        'open pdf "Book"; pause audio',
      ]) {
        expect(MascotPdfRequest.parse(text), isNull, reason: text);
      }
    },
  );

  late Directory root;
  late RecentFile a, b;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('sara-named-pdf-');
    a = RecentFile(
      id: 'a',
      title: 'Book',
      type: RecentFileType.localPdf,
      localPath: '${root.path}/a.pdf',
      lastOpened: DateTime.utc(2026, 12, 3),
    );
    b = RecentFile(
      id: 'b',
      title: 'Book Two',
      type: RecentFileType.localPdf,
      localPath: '${root.path}/b.pdf',
      lastOpened: DateTime.utc(2026, 12, 2),
    );
    for (final file in [a, b]) {
      await File(file.localPath!).writeAsString('%PDF-1.7\n${'0' * 160}');
    }
  });
  tearDown(() => root.delete(recursive: true));

  Future<MascotActionStatus> run({
    String title = 'Book',
    int? page,
    List<RecentFile>? entries,
    Future<RecentFile?> Function(List<RecentFile>)? choose,
    Future<int> Function(String)? count,
    Future<void> Function(RecentFile, int?)? open,
    bool Function()? current,
  }) => executeMascotNamedPdf(
    request: MascotPdfRequest(title: title, pageNumber: page),
    loadRecentFiles: () async => entries ?? [b, a],
    choose: choose ?? (_) async => fail('unexpected selection'),
    loadPageCount: count ?? (_) async => fail('unexpected page-count request'),
    openViewer: open ?? (_, __) async => fail('unexpected navigation'),
    isCurrent: current ?? () => true,
  );

  test(
    'unique exact title beats partial matches; no page leaves bookmark intact',
    () async {
      expect(
        await run(
          title: '  BOOK.pdf  ',
          open: (file, index) async {
            expect(file, same(a));
            expect(index, isNull);
          },
        ),
        MascotActionStatus.opened,
      );
    },
  );

  test(
    'partial title always requires selection, even with one candidate',
    () async {
      var choices = 0;
      expect(
        await run(
          title: 'Two',
          choose: (files) async {
            choices++;
            expect(files, [b]);
            return files.single;
          },
          open: (file, _) async {
            expect(file, same(b));
          },
        ),
        MascotActionStatus.opened,
      );
      expect(choices, 1);
    },
  );

  test(
    'duplicate titles require explicit selection with real identity',
    () async {
      final duplicate = b.copyWith(title: 'Book');
      expect(
        await run(
          entries: [a, duplicate],
          choose: (files) async {
            expect(files.length, 2);
            return duplicate;
          },
          open: (file, _) async {
            expect(file, same(duplicate));
          },
        ),
        MascotActionStatus.opened,
      );
    },
  );

  test(
    'forged selection, unknown title and cloud/text entries never open',
    () async {
      expect(
        await run(
          title: 'Boo',
          choose: (_) async => a.copyWith(localPath: '/forged.pdf'),
        ),
        MascotActionStatus.unsupported,
      );
      expect(await run(title: 'Unknown'), MascotActionStatus.unsupported);
      final text = RecentFile(
        id: 'text',
        title: 'Book',
        type: RecentFileType.localText,
        localPath: a.localPath,
        lastOpened: a.lastOpened,
      );
      expect(await run(entries: [text]), MascotActionStatus.unsupported);
    },
  );

  test('cancelling selection opens nothing', () async {
    expect(
      await run(title: 'Boo', choose: (_) async => null),
      MascotActionStatus.cancelled,
    );
  });

  test('missing selected file does not fall back to another book', () async {
    await File(a.localPath!).delete();
    expect(await run(), MascotActionStatus.failed);
  });

  test(
    'page one and last page are validated and converted exactly once',
    () async {
      for (final page in [1, 25]) {
        expect(
          await run(
            page: page,
            count: (path) async {
              expect(path, a.localPath);
              return 25;
            },
            open: (file, index) async {
              expect(file, same(a));
              expect(index, page - 1);
            },
          ),
          MascotActionStatus.opened,
        );
      }
    },
  );

  test('out-of-range pages fail without clamping or opening viewer', () async {
    expect(
      await run(page: 26, count: (_) async => 25),
      MascotActionStatus.failed,
    );
    expect(
      await run(page: 1, count: (_) async => 0),
      MascotActionStatus.failed,
    );
    expect(await run(page: 0), MascotActionStatus.unsupported);
  });

  test('native count and viewer errors cannot yield opened receipts', () async {
    expect(
      await run(
        page: 1,
        count: (_) async => throw StateError('encrypted or broken'),
      ),
      MascotActionStatus.failed,
    );
    expect(
      await run(open: (_, __) async => throw StateError('navigation failed')),
      MascotActionStatus.failed,
    );
  });

  test('cancel during page-count load prevents navigation', () async {
    var current = true;
    final pending = Completer<int>();
    final started = Completer<void>();
    final result = run(
      page: 2,
      current: () => current,
      count: (_) {
        started.complete();
        return pending.future;
      },
    );
    await started.future;
    current = false;
    pending.complete(10);
    expect(await result, MascotActionStatus.cancelled);
  });

  test('cancel during candidate selection prevents navigation', () async {
    var current = true;
    final pending = Completer<RecentFile?>();
    final started = Completer<void>();
    final result = run(
      title: 'Boo',
      current: () => current,
      choose: (_) {
        started.complete();
        return pending.future;
      },
    );
    await started.future;
    current = false;
    pending.complete(a);
    expect(await result, MascotActionStatus.cancelled);
  });

  test('file removed during native page-count load is rechecked', () async {
    expect(
      await run(
        page: 1,
        count: (_) async {
          await File(a.localPath!).delete();
          return 10;
        },
      ),
      MascotActionStatus.failed,
    );
  });

  test('explicit page zero overrides a later bookmark in viewer resolver', () {
    expect(resolvePdfInitialPage([0, null, 87], 100), 0);
    expect(resolvePdfInitialPage([24, null, 87], 100), 24);
    expect(resolvePdfInitialPage([null, null, 87], 100), 87);
    expect(resolvePdfInitialPage([-1, 100, 3], 100), 3);
    expect(resolvePdfInitialPage([0], 0), isNull);
  });

  test(
    'native host disposes count handle and passes only recorded path/page index',
    () {
      final source = File('lib/screens/main_shell.dart').readAsStringSync();
      final host = source.substring(
        source.indexOf('Future<MascotActionStatus> _executeSaraPdfRequest'),
        source.indexOf('Future<MascotActionStatus> _executeSaraTool'),
      );
      expect(host, contains('pdfrx.PdfDocument.openFile(path)'));
      expect(host, contains('finally { await document.dispose(); }'));
      expect(host, contains('pdfPath: file.localPath!'));
      expect(host, contains('initialPageIndex: pageIndex'));
      final viewer = File(
        'lib/features/pdf_reader/pdf_reader_screen.dart',
      ).readAsStringSync();
      expect(viewer, contains('resolvePdfInitialPage(['));
    },
  );
}
