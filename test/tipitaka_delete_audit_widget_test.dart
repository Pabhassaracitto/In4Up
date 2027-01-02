// TIPI-DB-DELETE-AUDIT-001 — widget contract for the Tipiṭaka data manager.
//
// Owner report #412: tapping "delete Tipiṭaka database" appeared to do nothing.
// What the old screen did wrong:
//   * `_busy` was only set AFTER the confirmation dialog closed, so a double
//     tap could open two dialogs and queue two deletions;
//   * the buttons were silently disabled while busy and nothing explained why
//     a deletion queued behind an import never seemed to start;
//   * the confirmation copy promised "you can import again at any time" and
//     did not state the real deletion scope;
//   * when the database was missing/broken the management card (and with it
//     the only delete/restore entry points) was not rendered at all;
//   * the result of the operation was never inspected: success was shown even
//     when the service reported nothing removed or a partial failure.
//
// HUB review round 2: the repaired screen offered "restore the bundled
// sample" whenever the DB was not ready — including when a REAL (or corrupt)
// database file was on disk, because `restoreBundledDemo()` forced a copy
// over it. Restore is now fail-closed AND hidden while any file exists; the
// screen explains instead of offering an overwrite.
//
// The screen runs against a REAL SQLite database created in a temp folder,
// with:
//   * a fake `PathProviderPlatform` pointing at that folder;
//   * `databaseFactoryFfiNoIsolate` (in-process SQLite) instead of the isolate
//     factory — a widget test + the isolate plugin hangs on CI
//     (`.github/workflows/app_analyze.yml`, DICT step);
//   * `tester.runAsync` around real file I/O (see `_wait`).
//
// Not wired into CI by this change: THƯ-51 forbids editing
// `.github/workflows/**`; the HUB extends the step list.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/tipitaka/screens/download_screen.dart';
import 'package:in4up/features/tipitaka/services/db_service.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _Documents extends PathProviderPlatform {
  _Documents(this.root);

  final String root;

  @override
  Future<String?> getApplicationDocumentsPath() async => root;
}

Future<void> _seedInstalled(String path) async {
  final db = await databaseFactoryFfiNoIsolate.openDatabase(path);
  await db.execute('''
    CREATE TABLE tipitaka_collections (
      id INTEGER PRIMARY KEY, name_pali TEXT NOT NULL DEFAULT '',
      name_en TEXT NOT NULL DEFAULT '', name_vi TEXT NOT NULL DEFAULT '',
      order_index INTEGER NOT NULL DEFAULT 0
    )
  ''');
  await db.execute('''
    CREATE TABLE tipitaka_books (
      id INTEGER PRIMARY KEY, collection_id INTEGER NOT NULL DEFAULT 0,
      code TEXT NOT NULL DEFAULT '', name_pali TEXT NOT NULL DEFAULT '',
      name_en TEXT NOT NULL DEFAULT '', name_vi TEXT NOT NULL DEFAULT '',
      order_index INTEGER NOT NULL DEFAULT 0, metadata_json TEXT
    )
  ''');
  await db.execute('''
    CREATE TABLE tipitaka_segments (
      id INTEGER PRIMARY KEY, book_id INTEGER NOT NULL DEFAULT 0,
      section_id INTEGER, reference TEXT NOT NULL DEFAULT '',
      paragraph_no INTEGER, block_type TEXT NOT NULL DEFAULT 'paragraph',
      pali_text TEXT NOT NULL DEFAULT '', translation_en TEXT,
      translation_vi TEXT, translation_my TEXT, translation_th TEXT,
      order_index INTEGER NOT NULL DEFAULT 0
    )
  ''');
  await db.execute('''
    CREATE TABLE tipitaka_translations (
      segment_id INTEGER NOT NULL, language_code TEXT NOT NULL,
      text TEXT NOT NULL DEFAULT '', PRIMARY KEY(segment_id, language_code)
    )
  ''');
  await db.execute('''
    CREATE TABLE tipitaka_import_history (
      source_sha256 TEXT PRIMARY KEY, source_name TEXT NOT NULL DEFAULT '',
      language_code TEXT NOT NULL DEFAULT '', imported_at INTEGER NOT NULL,
      imported_rows INTEGER NOT NULL DEFAULT 0
    )
  ''');
  await db.insert('tipitaka_collections', {
    'id': 1,
    'name_pali': 'Sutta Piṭaka',
    'name_en': 'Sutta Piṭaka',
    'name_vi': 'Tạng Kinh',
    'order_index': 1,
  });
  await db.insert('tipitaka_books', {
    'id': 1,
    'collection_id': 1,
    'code': 'MN01M_MUL',
    'name_pali': 'Mūlapariyāyasuttaṃ',
    'name_en': '',
    'name_vi': '',
    'order_index': 0,
    'metadata_json': null,
  });
  await db.insert('tipitaka_segments', {
    'id': 1,
    'book_id': 1,
    'reference': 'MN 1',
    'block_type': 'paragraph',
    'pali_text': 'Evaṃ me sutaṃ.',
    'translation_vi': 'Ta đã nghe như vầy.',
    'order_index': 0,
  });
  await db.insert('tipitaka_import_history', {
    'source_sha256': 'hash-vi',
    'source_name': 'tipitaka_vietnamese.db',
    'language_code': 'vi',
    'imported_at': 1000,
    'imported_rows': 1,
  });
  await db.close();
}

/// Pumps the screen on a tall surface: `ListView` builds children lazily, and
/// these tests assert on the management card below the header without having
/// to scroll for every expectation.
Future<void> _pumpScreen(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(900, 2600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(_host());
}

Widget _host() => MaterialApp(
      locale: const Locale('vi'),
      supportedLocales: const [Locale('vi'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const TipitakaDownloadScreen(),
    );

/// Pumps frames while letting real file/SQLite I/O complete between them.
/// (`pumpAndSettle` would spin forever on the progress indicators.)
Future<void> _wait(WidgetTester tester, bool Function() condition) async {
  for (var i = 0; i < 600 && !condition(); i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
  expect(condition(), isTrue, reason: 'condition not reached after async I/O');
}

Future<bool> _exists(WidgetTester tester, String path) async =>
    (await tester.runAsync(() => File(path).exists()))!;

void main() {
  late Directory sandbox;
  late Directory documents;
  late String appDir;
  late String installedPath;
  late PathProviderPlatform previousPaths;

  setUpAll(() {
    // In-process factory: the isolate-backed FFI factory never settles inside
    // the widget test's fake async zone.
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    // The screen opens the DB -> the desktop bootstrap would overwrite the
    // factory chosen above; tell it to leave ours alone.
    TipitakaDb.debugSkipDesktopFactoryBootstrap = true;
    sandbox = await Directory.systemTemp.createTemp('in4up-delete-widget-');
    documents = Directory(p.join(sandbox.path, 'docs'));
    await documents.create(recursive: true);
    previousPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _Documents(documents.path);
    appDir = p.join(documents.path, 'in4up', 'tipitaka');
    await Directory(appDir).create(recursive: true);
    installedPath = p.join(appDir, 'tipitaka.sqlite');
    await _seedInstalled(installedPath);
  });

  tearDown(() async {
    await TipitakaDb.close();
    PathProviderPlatform.instance = previousPaths;
    TipitakaDb.debugSetBundledAssetLoader(null);
    TipitakaDb.debugSkipDesktopFactoryBootstrap = false;
    await Process.run('chmod', ['-R', 'u+rwX', sandbox.path]);
    if (await sandbox.exists()) await sandbox.delete(recursive: true);
  });

  testWidgets('tapping delete asks for confirmation with the real scope; '
      'cancelling changes nothing', (tester) async {
    await _pumpScreen(tester);
    await _wait(
      tester,
      () => find.text('Quản lý dữ liệu').evaluate().isNotEmpty,
    );

    await tester.ensureVisible(find.text('Xóa toàn bộ cơ sở dữ liệu'));
    await tester.tap(find.text('Xóa toàn bộ cơ sở dữ liệu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Xóa cơ sở dữ liệu Tipiṭaka?'), findsOneWidget);
    // The dialog states the real scope and does NOT promise a painless undo.
    final dialog = find.byType(AlertDialog);
    expect(
      find.descendant(of: dialog, matching: find.textContaining('DB đã cài')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: dialog,
        matching: find.textContaining('import lại bất kỳ lúc nào'),
      ),
      findsNothing,
    );

    await tester.tap(find.widgetWithText(TextButton, 'Hủy'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(AlertDialog), findsNothing);
    expect(await _exists(tester, installedPath), isTrue,
        reason: 'cancelling the dialog must not touch the database');
    expect(find.text('Đã xóa cơ sở dữ liệu Tipiṭaka.'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('confirming deletes the DB, refreshes the screen and reports '
      'the verified result', (tester) async {
    await _pumpScreen(tester);
    await _wait(
      tester,
      () => find.text('Quản lý dữ liệu').evaluate().isNotEmpty,
    );
    expect(find.text('Cơ sở dữ liệu đã sẵn sàng'), findsOneWidget);

    await tester.ensureVisible(find.text('Xóa toàn bộ cơ sở dữ liệu'));
    await tester.tap(find.text('Xóa toàn bộ cơ sở dữ liệu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(FilledButton, 'Xoá'));
    await tester.pump(const Duration(milliseconds: 300));

    await _wait(
      tester,
      () => find.text('Đã xóa cơ sở dữ liệu Tipiṭaka.').evaluate().isNotEmpty,
    );
    expect(await _exists(tester, installedPath), isFalse);

    // The screen refreshed through the deletion marker: no fake "ready".
    await _wait(
      tester,
      () => find.text('Chưa có cơ sở dữ liệu hợp lệ').evaluate().isNotEmpty,
    );
    // Management stays reachable when the DB is gone (restore / delete):
    // the old screen only rendered the card when `info.isReady`, so a broken
    // or missing database had no way back without import.
    expect(find.text('Quản lý dữ liệu'), findsOneWidget);
    expect(find.text('Cơ sở dữ liệu chưa sẵn sàng'), findsOneWidget);
    // No file is left, so the fail-closed restore is allowed.
    expect(find.text('Khôi phục bản mẫu'), findsOneWidget);
    expect(find.text('Xóa toàn bộ cơ sở dữ liệu'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('a repeated tap before the dialog opens does not queue a second '
      'deletion', (tester) async {
    await _pumpScreen(tester);
    await _wait(
      tester,
      () => find.text('Quản lý dữ liệu').evaluate().isNotEmpty,
    );

    await tester.ensureVisible(find.text('Xóa toàn bộ cơ sở dữ liệu'));
    // Two taps in the same frame: the second one must be ignored because the
    // first already reserved the pending state BEFORE opening the dialog.
    await tester.tap(find.text('Xóa toàn bộ cơ sở dữ liệu'));
    await tester.tap(
      find.text('Xóa toàn bộ cơ sở dữ liệu'),
      warnIfMissed: false,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(AlertDialog), findsOneWidget);

    // Confirm once: exactly one deletion runs.
    await tester.tap(find.widgetWithText(FilledButton, 'Xoá'));
    await tester.pump(const Duration(milliseconds: 300));
    await _wait(
      tester,
      () => find.text('Đã xóa cơ sở dữ liệu Tipiṭaka.').evaluate().isNotEmpty,
    );
    expect(await _exists(tester, installedPath), isFalse);
    expect(find.text('Đã xóa cơ sở dữ liệu Tipiṭaka.'), findsOneWidget);
    // Let the snackbar expire: a second queued deletion would surface again.
    await tester.pump(const Duration(seconds: 6));
    expect(find.text('Đã xóa cơ sở dữ liệu Tipiṭaka.'), findsNothing,
        reason: 'a second queued deletion would raise a second snackbar');
    expect(find.text('Không có cơ sở dữ liệu để xóa.'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('a delete queued behind a write explains the wait and can be '
      'cancelled before it starts', (tester) async {
    final gate = Completer<void>();
    late Future<String> held;
    // Start the write in the REAL async zone so the queue tail is not stuck
    // behind the widget test's fake-async zone.
    await tester.runAsync(() async {
      held = TipitakaDb.debugWithImportLock(() async {
        await gate.future;
        return 'held';
      });
    });
    addTearDown(() async {
      if (!gate.isCompleted) gate.complete();
      await held;
    });

    await _pumpScreen(tester);
    await _wait(
      tester,
      () => find.text('Quản lý dữ liệu').evaluate().isNotEmpty,
    );
    // The card tells the user a write is running before any tap.
    expect(
      find.textContaining('Có tác vụ ghi dữ liệu đang chạy.'),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('Xóa toàn bộ cơ sở dữ liệu'));
    await tester.tap(find.text('Xóa toàn bộ cơ sở dữ liệu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(FilledButton, 'Xoá'));
    await tester.pump(const Duration(milliseconds: 300));

    // Queued: the card explains it is waiting for another task, not frozen.
    await _wait(
      tester,
      () => find
          .text('Đang chờ tác vụ khác xong trước khi bắt đầu.')
          .evaluate()
          .isNotEmpty,
    );
    expect(find.text('Đang xóa cơ sở dữ liệu…'), findsOneWidget);
    expect(find.text('Hủy thao tác này'), findsOneWidget);

    await tester.tap(find.text('Hủy thao tác này'));
    await tester.pump(const Duration(milliseconds: 300));
    await _wait(
      tester,
      () => find.text('Đã hủy thao tác xóa.').evaluate().isNotEmpty,
    );

    expect(await _exists(tester, installedPath), isTrue,
        reason: 'a cancelled queued delete must not touch the database');
    expect(find.text('Hủy thao tác này'), findsNothing);
    expect(TipitakaDb.pendingWriteOperations.value, 1,
        reason: 'only the unrelated write is still queued/running');

    await tester.runAsync(() async {
      gate.complete();
      await held;
    });
    await _wait(
      tester,
      () => TipitakaDb.pendingWriteOperations.value == 0,
    );

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('purge demo asks for confirmation first', (tester) async {
    // A demo book is still "ready" content (collections/books/segments exist),
    // so the management card offers the cleanup.
    await tester.runAsync(() async {
      final db = await databaseFactoryFfiNoIsolate.openDatabase(installedPath);
      await db.update('tipitaka_books', {'code': 'DEMO', 'name_pali': 'Demo'});
      await db.close();
    });

    await _pumpScreen(tester);
    await _wait(
      tester,
      () => find.text('Dọn bản Demo').evaluate().isNotEmpty,
    );

    await tester.ensureVisible(find.text('Dọn bản Demo'));
    await tester.tap(find.text('Dọn bản Demo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Dọn bản Demo?'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Hủy'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Dọn bản Demo?'), findsNothing);
    expect(await _exists(tester, installedPath), isTrue);

    // Confirming runs the purge and reports its real result.
    await tester.tap(find.text('Dọn bản Demo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(FilledButton, 'Xoá'));
    await tester.pump(const Duration(milliseconds: 300));
    await _wait(
      tester,
      () => find.text('Đã dọn bản Demo.').evaluate().isNotEmpty,
    );
    expect(await _exists(tester, installedPath), isTrue,
        reason: 'demo cleanup keeps the database file, only rows are purged');

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('restore brings the sample back only when no file exists',
      (tester) async {
    // No DB file at all (the post-delete state) + the deletion marker present.
    await tester.runAsync(() async {
      await TipitakaDb.close();
      final f = File(installedPath);
      if (await f.exists()) await f.delete();
      await File(p.join(appDir, '.demo_disabled')).writeAsString('deleted');
    });
    // Serve a valid sample through the test seam (widget tests cannot load
    // the real asset bundle channel from a real asset on disk without the
    // Flutter engine setup). Real file/SQLite I/O must run outside the
    // fake-async zone.
    final samplePath = p.join(sandbox.path, 'sample.sqlite');
    await tester.runAsync(() async {
      await _seedInstalled(samplePath);
      final sampleBytes = await File(samplePath).readAsBytes();
      TipitakaDb.debugSetBundledAssetLoader(
        (key) async => ByteData.sublistView(Uint8List.fromList(sampleBytes)),
      );
    });

    await _pumpScreen(tester);
    await _wait(
      tester,
      () => find.text('Quản lý dữ liệu').evaluate().isNotEmpty,
    );
    expect(find.text('Khôi phục bản mẫu'), findsOneWidget);

    await tester.ensureVisible(find.text('Khôi phục bản mẫu'));
    await tester.tap(find.text('Khôi phục bản mẫu'));
    await tester.pump(const Duration(milliseconds: 300));
    await _wait(
      tester,
      () => find.text('Đã khôi phục bản mẫu.').evaluate().isNotEmpty,
    );
    expect(await _exists(tester, installedPath), isTrue);
    expect(await _exists(tester, p.join(appDir, '.demo_disabled')), isFalse,
        reason: 'the marker is cleared only after a verified restore');
    await _wait(
      tester,
      () => find.text('Cơ sở dữ liệu đã sẵn sàng').evaluate().isNotEmpty,
    );
    // With the DB present again, the restore button is gone.
    expect(find.text('Khôi phục bản mẫu'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('a corrupt database file is never offered for overwrite',
      (tester) async {
    // Simulate the HUB-reported hazard: the user's real database is corrupt
    // and the old screen offered "restore the bundled sample", which silently
    // replaced the file. The screen must now explain instead.
    await tester.runAsync(() async {
      await TipitakaDb.close();
      await File(installedPath).writeAsBytes(
        List<int>.generate(4096, (i) => (i * 37) % 251),
      );
    });

    await _pumpScreen(tester);
    await _wait(
      tester,
      () => find.text('Quản lý dữ liệu').evaluate().isNotEmpty,
    );
    expect(find.text('Khôi phục bản mẫu'), findsNothing,
        reason: 'a file exists at the installed path — restore would overwrite it');
    expect(
      find.textContaining('Đã có tệp cơ sở dữ liệu trên máy nhưng không đọc được.'),
      findsOneWidget,
    );
    expect(find.text('Xóa toàn bộ cơ sở dữ liệu'), findsOneWidget,
        reason: 'the explicit delete stays available as the recovery path');

    // A real restore attempt through the service must also fail closed.
    Object? restoreError;
    await tester.runAsync(() async {
      try {
        await TipitakaDb.restoreBundledDemo();
      } catch (error) {
        restoreError = error;
      }
    });
    expect(restoreError, isA<TipitakaDatabaseException>());

    final bytes = await tester.runAsync(() => File(installedPath).readAsBytes());
    expect(bytes, isNotNull);
    expect(bytes!.length, 4096,
        reason: 'the corrupt file is preserved byte-for-byte');

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('disposing the screen during a queued delete does not crash',
      (tester) async {
    final gate = Completer<void>();
    late Future<String> held;
    await tester.runAsync(() async {
      held = TipitakaDb.debugWithImportLock(() async {
        await gate.future;
        return 'held';
      });
    });
    addTearDown(() async {
      if (!gate.isCompleted) gate.complete();
      await held;
    });

    await _pumpScreen(tester);
    await _wait(
      tester,
      () => find.text('Quản lý dữ liệu').evaluate().isNotEmpty,
    );
    await tester.ensureVisible(find.text('Xóa toàn bộ cơ sở dữ liệu'));
    await tester.tap(find.text('Xóa toàn bộ cơ sở dữ liệu'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(FilledButton, 'Xoá'));
    await tester.pump(const Duration(milliseconds: 300));
    await _wait(
      tester,
      () => find.text('Hủy thao tác này').evaluate().isNotEmpty,
    );

    // Leave the screen while the operation is still queued.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);

    // When the queue frees up, the abandoned deletion still runs to completion
    // (it was confirmed) and decrements the counter without a setState error.
    await tester.runAsync(() async {
      gate.complete();
      await held;
    });
    for (var i = 0;
        i < 300 && TipitakaDb.pendingWriteOperations.value > 0;
        i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pump(const Duration(seconds: 6));
    expect(tester.takeException(), isNull);
    expect(TipitakaDb.pendingWriteOperations.value, 0);
    expect(await _exists(tester, installedPath), isFalse,
        reason: 'the confirmed deletion completes even after the screen closes');
  });
}
