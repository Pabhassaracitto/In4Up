// TIPI-DB-DELETE-AUDIT-001 — service-level contract for deleting Tipiṭaka data.
//
// Owner report #412: tapping "delete Tipiṭaka database" appeared to do nothing.
// The service is where the lie was possible: `remove()` swallowed
// `FileSystemException`s, the UI always showed "deleted", and the sticky
// `.demo_disabled` marker was written AFTER the files were gone (a crash or a
// failed marker write let `openReady()` re-seed the bundled demo).
//
// HUB review round 2 (safety): `restoreBundledDemo()` used to call
// `copyBundledDatabaseIfPresent(force: true)`, which DELETED whatever file
// was at the installed path and validated the sample afterwards — a real or
// corrupt user database could be wiped by "restore the bundled sample".
// Restore is now FAIL-CLOSED: it stages + validates the sample first and
// refuses whenever any file exists at the installed path.
//
// These tests run the REAL SQLite (sqflite_common_ffi) against a throw-away
// temp database installed through a fake `PathProviderPlatform`. They are
// plain `test()` (never `testWidgets`) because a widget + real sqflite plugin
// combination hangs on CI (see `.github/workflows/app_analyze.yml`, DICT step).
//
// Not wired into CI by this change: THƯ-51 forbids editing
// `.github/workflows/**`; the step list has to be extended by the HUB.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/tipitaka/services/db_service.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _Documents extends PathProviderPlatform {
  _Documents(this.root);

  final String root;

  @override
  Future<String?> getApplicationDocumentsPath() async => root;
}

/// One row of every table the usability probe requires, so the installed DB is
/// treated as real content (not the demo, not empty).
Future<void> _seedInstalled(String path, {bool demoBook = false}) async {
  final db = await databaseFactoryFfi.openDatabase(path);
  await db.execute('''
    CREATE TABLE IF NOT EXISTS tipitaka_collections (
      id INTEGER PRIMARY KEY, name_pali TEXT NOT NULL DEFAULT '',
      name_en TEXT NOT NULL DEFAULT '', name_vi TEXT NOT NULL DEFAULT '',
      order_index INTEGER NOT NULL DEFAULT 0
    )
  ''');
  await db.execute('''
    CREATE TABLE IF NOT EXISTS tipitaka_books (
      id INTEGER PRIMARY KEY, collection_id INTEGER NOT NULL DEFAULT 0,
      code TEXT NOT NULL DEFAULT '', name_pali TEXT NOT NULL DEFAULT '',
      name_en TEXT NOT NULL DEFAULT '', name_vi TEXT NOT NULL DEFAULT '',
      order_index INTEGER NOT NULL DEFAULT 0, metadata_json TEXT
    )
  ''');
  await db.execute('''
    CREATE TABLE IF NOT EXISTS tipitaka_segments (
      id INTEGER PRIMARY KEY, book_id INTEGER NOT NULL DEFAULT 0,
      section_id INTEGER, reference TEXT NOT NULL DEFAULT '',
      paragraph_no INTEGER, block_type TEXT NOT NULL DEFAULT 'paragraph',
      pali_text TEXT NOT NULL DEFAULT '', translation_en TEXT,
      translation_vi TEXT, translation_my TEXT, translation_th TEXT,
      order_index INTEGER NOT NULL DEFAULT 0
    )
  ''');
  await db.execute('''
    CREATE TABLE IF NOT EXISTS tipitaka_translations (
      segment_id INTEGER NOT NULL, language_code TEXT NOT NULL,
      text TEXT NOT NULL DEFAULT '', PRIMARY KEY(segment_id, language_code)
    )
  ''');
  await db.execute('''
    CREATE TABLE IF NOT EXISTS tipitaka_import_history (
      source_sha256 TEXT PRIMARY KEY, source_name TEXT NOT NULL DEFAULT '',
      language_code TEXT NOT NULL DEFAULT '', imported_at INTEGER NOT NULL,
      imported_rows INTEGER NOT NULL DEFAULT 0
    )
  ''');
  await db.insert(
    'tipitaka_collections',
    {
      'id': 1,
      'name_pali': 'Sutta Piṭaka',
      'name_en': 'Sutta Piṭaka',
      'name_vi': 'Tạng Kinh',
      'order_index': 1,
    },
    conflictAlgorithm: ConflictAlgorithm.ignore,
  );
  await db.insert(
    'tipitaka_books',
    {
      'id': 1,
      'collection_id': 1,
      'code': demoBook ? 'DEMO' : 'MN01M_MUL',
      'name_pali': demoBook ? 'Demo book' : 'Mūlapariyāyasuttaṃ',
      'name_en': '',
      'name_vi': '',
      'order_index': 0,
      'metadata_json': null,
    },
    conflictAlgorithm: ConflictAlgorithm.ignore,
  );
  await db.insert(
    'tipitaka_segments',
    {
      'id': 1,
      'book_id': 1,
      'reference': 'MN 1',
      'block_type': 'paragraph',
      'pali_text': 'Evaṃ me sutaṃ.',
      'translation_vi': 'Ta đã nghe như vầy.',
      'order_index': 0,
    },
    conflictAlgorithm: ConflictAlgorithm.ignore,
  );
  await db.insert(
    'tipitaka_translations',
    {
      'segment_id': 1,
      'language_code': 'zh_TW',
      'text': '如是我聞',
    },
    conflictAlgorithm: ConflictAlgorithm.ignore,
  );
  await db.insert(
    'tipitaka_import_history',
    {
      'source_sha256': 'hash-vi',
      'source_name': 'tipitaka_vietnamese.db',
      'language_code': 'vi',
      'imported_at': 1000,
      'imported_rows': 1,
    },
    conflictAlgorithm: ConflictAlgorithm.ignore,
  );
  await db.close();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory sandbox;
  late Directory documents;
  late String installedPath;
  late String appDir;
  late String markerPath;
  late PathProviderPlatform previousPaths;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    sandbox = await Directory.systemTemp.createTemp('in4up-delete-audit-');
    documents = Directory(p.join(sandbox.path, 'docs'));
    await documents.create(recursive: true);
    previousPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _Documents(documents.path);
    appDir = p.join(documents.path, 'in4up', 'tipitaka');
    await Directory(appDir).create(recursive: true);
    installedPath = p.join(appDir, 'tipitaka.sqlite');
    markerPath = p.join(appDir, '.demo_disabled');
    await _seedInstalled(installedPath);
  });

  tearDown(() async {
    await TipitakaDb.close();
    PathProviderPlatform.instance = previousPaths;
    TipitakaDb.debugSetBundledAssetLoader(null);
    TipitakaDb.debugSkipDesktopFactoryBootstrap = false;
    // A test may have made a directory read-only to simulate a locked file.
    await Process.run('chmod', ['-R', 'u+rwX', sandbox.path]);
    if (await sandbox.exists()) await sandbox.delete(recursive: true);
  });

  group('deleteDatabase — installed DB (sticky marker + verification)', () {
    test('removes DB, sidecars and packs; writes the sticky marker', () async {
      final sidecars = <String>[
        '.bak',
        '.swap',
        '.part',
        '.importing-123',
        '-journal',
        '-wal',
        '-shm',
      ];
      for (final suffix in sidecars) {
        await File('$installedPath$suffix').writeAsString('stale');
      }
      final packs = Directory(p.join(appDir, 'packs'));
      await packs.create(recursive: true);
      final pack = File(p.join(packs.path, 'vi.zip'));
      await pack.writeAsString('zip-bytes');

      final revision = TipitakaDb.importRevision.value;
      final result = await TipitakaDb.deleteDatabase();
      expect(await File(installedPath).exists(), isFalse);
      for (final suffix in sidecars) {
        expect(await File('$installedPath$suffix').exists(), isFalse,
            reason: 'sidecar $suffix must be removed');
      }
      expect(await pack.exists(), isFalse);
      expect(await File(markerPath).exists(), isTrue,
          reason: 'the marker must be on disk so openReady does not re-seed '
              'the bundled demo');
      // DB + 7 sidecars + 1 downloaded pack.
      expect(result.removedFiles, 9);
      expect(result.removedBytes, greaterThan(0));
      expect(result.failedRemovals, 0);
      expect(result.isPartial, isFalse);
      expect(result.isEmpty, isFalse);
      expect(TipitakaDb.importRevision.value, revision + 1);
    });

    test('deleteDownloadedPacks: false keeps downloaded packs', () async {
      final packs = Directory(p.join(appDir, 'packs'));
      await packs.create(recursive: true);
      final pack = File(p.join(packs.path, 'vi.zip'));
      await pack.writeAsString('zip-bytes');
      await TipitakaDb.deleteDatabase(deleteDownloadedPacks: false);
      expect(await File(installedPath).exists(), isFalse);
      expect(await pack.exists(), isTrue);
    });

    test('a pack that cannot be deleted is reported, not hidden', () async {
      // A read-only packs folder makes the contained file un-unlinkable.
      final packs = Directory(p.join(appDir, 'packs'));
      await packs.create(recursive: true);
      final locked = File(p.join(packs.path, 'locked.zip'));
      await locked.writeAsString('locked');
      await Process.run('chmod', ['555', packs.path]);

      final result = await TipitakaDb.deleteDatabase();
      expect(await File(installedPath).exists(), isFalse);
      expect(result.failedRemovals, greaterThan(0),
          reason: 'a pack that stayed on disk must be counted as a failure');
      expect(result.isPartial, isTrue);
      await Process.run('chmod', ['755', packs.path]);
    });

    test('nothing is deleted when the sticky marker cannot be written', () async {
      // Fresh, EMPTY documents folder: if it cannot be written at all, the
      // marker can never exist, while the installed DB file (inside
      // `in4up/tipitaka`) cannot be removed either. Must throw, not pretend.
      final emptyDocs = Directory(p.join(sandbox.path, 'empty-docs'));
      await emptyDocs.create();
      PathProviderPlatform.instance = _Documents(emptyDocs.path);
      await Process.run('chmod', ['555', emptyDocs.path]);
      try {
        await expectLater(
          TipitakaDb.deleteDatabase(),
          throwsA(isA<TipitakaDatabaseException>()),
        );
        expect(await File(installedPath).exists(), isTrue,
            reason: 'no file may disappear before the deletion is recorded');
        expect(await File(markerPath).exists(), isFalse);
      } finally {
        await Process.run('chmod', ['755', emptyDocs.path]);
        PathProviderPlatform.instance = _Documents(documents.path);
      }
    });

    test('nothing is deleted when the marker file itself cannot be written',
        () async {
      // The marker path is occupied by a directory: writing the marker fails
      // even though the app folder itself is writable.
      await Directory(markerPath).create();
      await expectLater(
        TipitakaDb.deleteDatabase(),
        throwsA(isA<TipitakaDatabaseException>()),
      );
      expect(await File(installedPath).exists(), isTrue);
      expect(await Directory(markerPath).exists(), isTrue,
          reason: 'the blocking directory is not papered over');
    });
  });

  group('deleteDatabase — explicit destination (no marker, verified)', () {
    test('a target that refuses to go makes the call throw', () async {
      final extra = Directory(p.join(sandbox.path, 'locked-explicit'));
      await extra.create();
      final target = p.join(extra.path, 'tipitaka.sqlite');
      await _seedInstalled(target);
      await Process.run('chmod', ['555', extra.path]);
      try {
        await expectLater(
          TipitakaDb.deleteDatabase(destinationPath: target),
          throwsA(isA<TipitakaDatabaseException>()),
          reason: 'never report success when the target is still on disk',
        );
        expect(await File(target).exists(), isTrue);
      } finally {
        await Process.run('chmod', ['755', extra.path]);
      }
    });

    test('removes the given DB file and its backup sidecar', () async {
      final extra = Directory(p.join(sandbox.path, 'explicit'));
      await extra.create();
      final target = p.join(extra.path, 'tipitaka.sqlite');
      await _seedInstalled(target);
      await File('$target.bak').writeAsString('stale');

      final result = await TipitakaDb.deleteDatabase(destinationPath: target);
      expect(await File(target).exists(), isFalse);
      expect(await File('$target.bak').exists(), isFalse);
      expect(result.removedFiles, 2);
      expect(result.failedRemovals, 0);
      // Explicit destination never touches the installed sticky marker.
      expect(await File(markerPath).exists(), isFalse);
    });
  });

  group('deleteLanguagePack — re-checked result, no resurrection', () {
    test('removes only that language and keeps Pāli/others', () async {
      final result = await TipitakaDb.deleteLanguagePack('vi',
          destinationPath: installedPath);
      expect(result.removedTranslations, greaterThan(0));
      expect(result.removedImports, 1);

      final db = await TipitakaDb.openAt(installedPath);
      final segments = await TipitakaDb.getSegmentsByBook(db, 1);
      expect(segments.single.canonicalPaliText, 'Evaṃ me sutaṃ.');
      expect(segments.single.translationFor('vi'), isEmpty);
      expect(segments.single.translationFor('zh-TW'), '如是我聞');
    });

    test('nothing to remove returns an empty result (not a fake success)',
        () async {
      final result = await TipitakaDb.deleteLanguagePack('de',
          destinationPath: installedPath);
      expect(result.isEmpty, isTrue);
      expect(await File(installedPath).exists(), isTrue);
    });
  });

  group('purgeDemoData — re-checked result', () {
    test('removes demo rows (kept table + columns from the leaker subset)',
        () async {
      // A readable DB (what the usability probe requires) whose only book is
      // the demo one. The minimal 5-table schema is used on purpose: it has no
      // tipitaka_user_notes / tipitaka_learning_items, like assets/db/tipitaka.sqlite.
      final demoPath = p.join(sandbox.path, 'demo-only.sqlite');
      await _seedInstalled(demoPath, demoBook: true);
      final result = await TipitakaDb.purgeDemoData(destinationPath: demoPath);
      expect(result.removedBooks, 1);
      expect(result.removedSegments, greaterThan(0));
      final db = await databaseFactoryFfi.openDatabase(demoPath);
      expect(await TipitakaDb.hasDemoData(db), isFalse);
      await db.close();
    });

    test('purgeDemoData keeps real books while removing the demo catalogue',
        () async {
      final mixedPath = p.join(sandbox.path, 'mixed.sqlite');
      final db = await databaseFactoryFfi.openDatabase(mixedPath);
      await db.execute('''
        CREATE TABLE tipitaka_collections (
          id INTEGER PRIMARY KEY, name_pali TEXT, name_en TEXT, name_vi TEXT,
          order_index INTEGER
        )
      ''');
      await db.execute('''
        CREATE TABLE tipitaka_books (
          id INTEGER PRIMARY KEY, collection_id INTEGER, code TEXT,
          name_pali TEXT, name_en TEXT, name_vi TEXT, order_index INTEGER,
          metadata_json TEXT
        )
      ''');
      await db.execute('''
        CREATE TABLE tipitaka_segments (
          id INTEGER PRIMARY KEY, book_id INTEGER, section_id INTEGER,
          reference TEXT, paragraph_no INTEGER, block_type TEXT, pali_text TEXT,
          translation_en TEXT, translation_vi TEXT, translation_my TEXT,
          translation_th TEXT, source_table TEXT, source_row_key TEXT,
          order_index INTEGER
        )
      ''');
      await db.execute('''
        CREATE TABLE tipitaka_translations (
          segment_id INTEGER, language_code TEXT, text TEXT,
          PRIMARY KEY (segment_id, language_code)
        )
      ''');
      await db.execute('''
        CREATE TABLE tipitaka_user_notes (
          id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER NOT NULL DEFAULT 1,
          segment_id INTEGER NOT NULL, note TEXT NOT NULL DEFAULT '', tags TEXT,
          created_at INTEGER NOT NULL DEFAULT 0, updated_at INTEGER NOT NULL DEFAULT 0
        )
      ''');
      await db.execute('''
        CREATE TABLE tipitaka_learning_items (
          id INTEGER PRIMARY KEY AUTOINCREMENT, user_id INTEGER NOT NULL DEFAULT 1,
          segment_id INTEGER NOT NULL, next_review_at INTEGER,
          memory_strength REAL NOT NULL DEFAULT 0,
          created_at INTEGER NOT NULL DEFAULT 0, updated_at INTEGER NOT NULL DEFAULT 0
        )
      ''');
      await db.execute('''
        CREATE TABLE tipitaka_highlights (
          id INTEGER PRIMARY KEY AUTOINCREMENT, book_id INTEGER NOT NULL,
          segment_id INTEGER NOT NULL, color TEXT NOT NULL DEFAULT 'yellow',
          note TEXT NOT NULL DEFAULT '', updated_at INTEGER NOT NULL DEFAULT 0
        )
      ''');
      await db.insert('tipitaka_collections', {
        'id': 1, 'name_pali': 'Tipiṭaka — bản demo', 'name_en': 'Demo',
        'name_vi': 'Tipiṭaka — bản demo', 'order_index': 0,
      });
      await db.insert('tipitaka_collections', {
        'id': 2, 'name_pali': 'Sutta Piṭaka', 'name_en': 'Sutta Piṭaka',
        'name_vi': 'Tạng Kinh', 'order_index': 1,
      });
      await db.insert('tipitaka_books', {
        'id': 1, 'collection_id': 1, 'code': 'DEMO', 'name_pali': 'Demo book',
        'name_en': '', 'name_vi': '', 'order_index': 0, 'metadata_json': null,
      });
      await db.insert('tipitaka_books', {
        'id': 2, 'collection_id': 2, 'code': 'MN01M_MUL',
        'name_pali': 'Mūlapariyāyasuttaṃ', 'name_en': '', 'name_vi': '',
        'order_index': 0, 'metadata_json': null,
      });
      await db.insert('tipitaka_segments', {
        'id': 1, 'book_id': 1, 'reference': 'DEMO 1', 'block_type': 'paragraph',
        'pali_text': 'demo', 'order_index': 0,
      });
      await db.insert('tipitaka_segments', {
        'id': 2, 'book_id': 2, 'reference': 'MN 1', 'block_type': 'paragraph',
        'pali_text': 'Evaṃ me sutaṃ.', 'translation_vi': 'Ta đã nghe như vầy.',
        'order_index': 0,
      });
      await db.insert('tipitaka_translations', {
        'segment_id': 2, 'language_code': 'zh_TW', 'text': '如是我聞',
      });
      await db.insert('tipitaka_highlights', {
        'id': 1, 'book_id': 2, 'segment_id': 2, 'color': 'yellow',
        'note': 'ghi chú', 'updated_at': 1,
      });
      await db.insert('tipitaka_user_notes', {
        'id': 1, 'segment_id': 2, 'note': 'ghi chú riêng',
      });
      await db.insert('tipitaka_learning_items', {
        'id': 1, 'segment_id': 2, 'memory_strength': 1.0,
      });
      await db.close();

      final result = await TipitakaDb.purgeDemoData(destinationPath: mixedPath);
      expect(result.removedBooks, 1);
      expect(result.removedSegments, 1);

      final after = await databaseFactoryFfi.openDatabase(mixedPath);
      final books = await after.query('tipitaka_books');
      expect(books.map((r) => r['code']), ['MN01M_MUL'],
          reason: 'the real book survives the demo cleanup');
      final segments = await after.query('tipitaka_segments');
      expect(segments.single['pali_text'], 'Evaṃ me sutaṃ.');
      expect((await after.query('tipitaka_translations')).length, 1);
      expect((await after.query('tipitaka_highlights')).length, 1);
      expect((await after.query('tipitaka_user_notes')).length, 1);
      expect((await after.query('tipitaka_learning_items')).length, 1);
      await after.close();
    });
  });

  group('queued writes — visible, cancellable before start, never interleaved',
      () {
    test('pendingWriteOperations reflects queued and running writes', () async {
      final gate = Completer<void>();
      final running = TipitakaDb.debugWithImportLock(() async {
        await gate.future;
        return 'first';
      });
      expect(TipitakaDb.pendingWriteOperations.value, 1);

      final token = TipitakaOperationCancelToken();
      final queued = TipitakaDb.deleteDatabase(
        destinationPath: installedPath,
        cancelToken: token,
      );
      expect(TipitakaDb.pendingWriteOperations.value, 2,
          reason: 'the queued delete must be visible to the UI');

      // Cancelling while queued aborts immediately and leaves the file alone.
      expect(token.cancel(), isTrue);
      await expectLater(
        queued,
        throwsA(isA<TipitakaOperationAbortedException>()),
      );
      expect(TipitakaDb.pendingWriteOperations.value, 1);
      expect(await File(installedPath).exists(), isTrue,
          reason: 'a cancelled queued delete must not touch the DB');

      gate.complete();
      expect(await running, 'first');
      await pumpEventQueue();
      expect(TipitakaDb.pendingWriteOperations.value, 0);
    });

    test('a delete queued behind a write runs only after it finishes',
        () async {
      final order = <String>[];
      final gate = Completer<void>();
      final first = TipitakaDb.debugWithImportLock(() async {
        order.add('write-start');
        await gate.future;
        order.add('write-end');
        return 'ok';
      });
      final token = TipitakaOperationCancelToken();
      final second = TipitakaDb.deleteDatabase(
        destinationPath: installedPath,
        cancelToken: token,
      );
      expect(token.isStarted, isFalse,
          reason: 'not started while it is still queued');
      gate.complete();
      await first;
      final result = await second;
      expect(token.isStarted, isTrue);
      expect(result.removedFiles, 1);
      expect(await File(installedPath).exists(), isFalse);
      expect(order, ['write-start', 'write-end']);
    });

    test('cancel() after the operation started returns false', () async {
      final gate = Completer<void>();
      final token = TipitakaOperationCancelToken();
      final first = TipitakaDb.debugWithImportLock(() async {
        await gate.future;
        return 'ok';
      });
      final second = TipitakaDb.deleteDatabase(
        destinationPath: installedPath,
        cancelToken: token,
      );
      gate.complete();
      await first;
      await second;
      expect(token.cancel(), isFalse,
          reason: 'files may already be gone — the caller must wait for the '
              'real result');
    });

    test('pendingWriteOperations drops back to zero after a failure', () async {
      await expectLater(
        TipitakaDb.debugWithImportLock<int>(() async {
          throw StateError('boom');
        }),
        throwsA(isA<StateError>()),
      );
      expect(TipitakaDb.pendingWriteOperations.value, 0);
    });
  });

  group('restoreBundledDemo — fail-closed, staged, serialized', () {
    Future<ByteData> sampleLoader() async {
      final samplePath = p.join(sandbox.path, 'bundled-sample.sqlite');
      final stale = File(samplePath);
      if (await stale.exists()) await stale.delete();
      await _seedInstalled(samplePath);
      final bytes = await File(samplePath).readAsBytes();
      return ByteData.sublistView(Uint8List.fromList(bytes));
    }

    Future<void> snapshotTree(String root, Map<String, List<int>> into) async {
      await for (final entity in Directory(root).list(recursive: true)) {
        if (entity is File) {
          into[entity.path] = await entity.readAsBytes();
        }
      }
    }

    test('refuses to claim success when no bundled sample is available',
        () async {
      await TipitakaDb.deleteDatabase();
      expect(await TipitakaDb.isBundledDemoDisabled(), isTrue);
      TipitakaDb.debugSetBundledAssetLoader(
        (key) async => throw FlutterError('asset missing'),
      );
      await expectLater(
        TipitakaDb.restoreBundledDemo(),
        throwsA(isA<TipitakaDatabaseException>()),
      );
      expect(await TipitakaDb.isBundledDemoDisabled(), isTrue,
          reason: 'a failed restore must keep the deletion marker so openReady '
              'does not re-seed a half-restored DB');
      expect(await File(installedPath).exists(), isFalse);
    });

    test('never overwrites an existing REAL database (bytes + sidecars intact)',
        () async {
      // A user database is installed and the user asks to "restore the sample"
      // to rescue it: the operation must fail closed.
      await File('$installedPath.bak').writeAsString('user-backup');
      await File('$installedPath-wal').writeAsString('user-wal');
      final before = <String, List<int>>{};
      await snapshotTree(documents.path, before);
      TipitakaDb.debugSetBundledAssetLoader((key) => sampleLoader());

      await expectLater(
        TipitakaDb.restoreBundledDemo(),
        throwsA(isA<TipitakaDatabaseException>()),
      );

      final after = <String, List<int>>{};
      await snapshotTree(documents.path, after);
      expect(after.keys.toSet(), before.keys.toSet(),
          reason: 'no file may appear, disappear or be renamed');
      for (final entry in before.entries) {
        expect(after[entry.key], entry.value,
            reason: '${entry.key} bytes must be unchanged');
      }
      expect(await TipitakaDb.installedDatabaseFileExists(), isTrue);
      expect(await TipitakaDb.isBundledDemoDisabled(), isFalse);
    });

    test('never overwrites a CORRUPT database the user may still recover',
        () async {
      await TipitakaDb.deleteDatabase();
      expect(await TipitakaDb.isBundledDemoDisabled(), isTrue);
      // A truncated / garbage file sits exactly where the installed DB lives.
      final corrupt = List<int>.generate(4096, (i) => (i * 37) % 251);
      await File(installedPath).writeAsBytes(corrupt);
      TipitakaDb.debugSetBundledAssetLoader((key) => sampleLoader());

      await expectLater(
        TipitakaDb.restoreBundledDemo(),
        throwsA(isA<TipitakaDatabaseException>()),
      );

      expect(await File(installedPath).readAsBytes(), corrupt,
          reason: 'the corrupt file is the user\'s only copy — keep it');
      expect(await TipitakaDb.isBundledDemoDisabled(), isTrue,
          reason: 'marker stays: nothing was restored');
      // No staging leftover from the aborted restore.
      final leftovers = Directory(appDir)
          .listSync()
          .whereType<File>()
          .where((f) => p.basename(f.path).contains('.importing-'))
          .toList();
      expect(leftovers, isEmpty);
    });

    test('a corrupt bundled sample fails BEFORE touching the installed path',
        () async {
      await TipitakaDb.deleteDatabase();
      TipitakaDb.debugSetBundledAssetLoader(
        (key) async => ByteData.sublistView(
          Uint8List.fromList(List<int>.filled(2048, 7)),
        ),
      );
      await expectLater(
        TipitakaDb.restoreBundledDemo(),
        throwsA(isA<TipitakaDatabaseException>()),
      );
      expect(await File(installedPath).exists(), isFalse,
          reason: 'an unusable sample must never be renamed into place');
      expect(await TipitakaDb.isBundledDemoDisabled(), isTrue);
      final leftovers = Directory(appDir)
          .listSync()
          .whereType<File>()
          .where((f) => p.basename(f.path).contains('.importing-'))
          .toList();
      expect(leftovers, isEmpty,
          reason: 'the rejected staging file is cleaned up');
    });

    test('an interrupted install (.swap) is recovered and blocks the restore',
        () async {
      // Simulate a crash in the middle of an atomic install: the real DB is
      // still inside `.swap` while the destination is missing.
      await File(installedPath).rename('$installedPath.swap');
      final swapBytes = await File('$installedPath.swap').readAsBytes();
      TipitakaDb.debugSetBundledAssetLoader((key) => sampleLoader());

      await expectLater(
        TipitakaDb.restoreBundledDemo(),
        throwsA(isA<TipitakaDatabaseException>()),
      );

      expect(await File(installedPath).exists(), isTrue,
          reason: 'the interrupted install is recovered, not overwritten');
      expect(await File(installedPath).readAsBytes(), swapBytes);
    });

    test('an import that lands while the restore is queued wins (no overwrite)',
        () async {
      await TipitakaDb.deleteDatabase();
      expect(await TipitakaDb.isBundledDemoDisabled(), isTrue);
      TipitakaDb.debugSetBundledAssetLoader((key) => sampleLoader());

      // Queue an import first, then a restore: the import creates the DB and
      // the restore must then refuse instead of replacing fresh data.
      final sourcePath = p.join(sandbox.path, 'vi-source.sqlite');
      await _seedInstalled(sourcePath);
      final imported = TipitakaDb.installDatabaseFile(
        sourcePath,
        destinationPath: installedPath,
      );
      final restore = TipitakaDb.restoreBundledDemo();
      // Attach the expectation BEFORE awaiting the import: the restore can
      // complete with its error the moment the import releases the lock.
      final restoreFuture =
          expectLater(restore, throwsA(isA<TipitakaDatabaseException>()));

      await imported;
      await restoreFuture;

      final db = await TipitakaDb.openAt(installedPath);
      final segments = await TipitakaDb.getSegmentsByBook(db, 1);
      expect(segments.single.canonicalPaliText, 'Evaṃ me sutaṃ.',
          reason: 'the imported database is what stays on disk');
      expect(await TipitakaDb.isBundledDemoDisabled(), isTrue,
          reason: 'the restore did not happen, so the marker stays');
    });

    test('a usable bundled sample restores the DB and clears the marker',
        () async {
      await TipitakaDb.deleteDatabase();
      expect(await TipitakaDb.isBundledDemoDisabled(), isTrue);

      final samplePath = p.join(sandbox.path, 'bundled-sample.sqlite');
      await _seedInstalled(samplePath);
      final bytes = await File(samplePath).readAsBytes();
      TipitakaDb.debugSetBundledAssetLoader(
        (key) async => ByteData.sublistView(Uint8List.fromList(bytes)),
      );

      await TipitakaDb.restoreBundledDemo();
      expect(await TipitakaDb.isBundledDemoDisabled(), isFalse);
      expect(await File(installedPath).exists(), isTrue);
      // Re-open: the restored sample is what openReady() serves from now on.
      final db = await TipitakaDb.openReady();
      final info = await TipitakaDb.info(db);
      expect(info.isReady, isTrue);
      expect(info.segmentCount, 1);
      expect(info.source.name, 'installed');
    });

    test('a failed rename leaves the directory and the marker untouched',
        () async {
      // Make the destination path a non-empty directory: writing the staging
      // file works, renaming it over a directory does not.
      await TipitakaDb.deleteDatabase();
      final blocker = Directory(installedPath);
      await blocker.create();
      await File(p.join(blocker.path, 'keep.txt')).writeAsString('keep');
      TipitakaDb.debugSetBundledAssetLoader((key) => sampleLoader());

      await expectLater(
        TipitakaDb.restoreBundledDemo(),
        throwsA(isA<TipitakaDatabaseException>()),
      );

      expect(await blocker.exists(), isTrue,
          reason: 'the blocking path is not deleted as a side effect');
      expect(await File(p.join(blocker.path, 'keep.txt')).exists(), isTrue);
      expect(await TipitakaDb.isBundledDemoDisabled(), isTrue,
          reason: 'the marker is only cleared after a verified restore');
      final leftovers = Directory(appDir)
          .listSync()
          .whereType<File>()
          .where((f) => p.basename(f.path).contains('.importing-'))
          .toList();
      expect(leftovers, isEmpty, reason: 'the staged sample is cleaned up');
    });

    test('copyBundledDatabaseIfPresent(force: true) never replaces a real DB',
        () async {
      final before = await File(installedPath).readAsBytes();
      // The asset loader would return a valid sample, yet the real seeded DB
      // on disk must win.
      TipitakaDb.debugSetBundledAssetLoader((key) => sampleLoader());
      final result = await TipitakaDb.copyBundledDatabaseIfPresent(force: true);
      expect(result, installedPath);
      expect(await File(installedPath).readAsBytes(), before,
          reason: 'force must never overwrite a real user database');
    });

    test('a staging write failure keeps the marker and leaves no partial file',
        () async {
      await TipitakaDb.deleteDatabase();
      TipitakaDb.debugSetBundledAssetLoader((key) => sampleLoader());
      await Process.run('chmod', ['555', appDir]);
      try {
        await expectLater(
          TipitakaDb.restoreBundledDemo(),
          throwsA(isA<TipitakaDatabaseException>()),
        );
        expect(await File(installedPath).exists(), isFalse);
        expect(await TipitakaDb.isBundledDemoDisabled(), isTrue,
            reason: 'nothing was restored, so the marker must stay');
      } finally {
        await Process.run('chmod', ['755', appDir]);
      }
      final leftovers = Directory(appDir)
          .listSync()
          .whereType<File>()
          .where((f) => p.basename(f.path).contains('.importing-'))
          .toList();
      expect(leftovers, isEmpty);
    });

    test('installedDatabaseFileExists reports a corrupt file as present',
        () async {
      expect(await TipitakaDb.installedDatabaseFileExists(), isTrue);
      await File(installedPath).writeAsBytes(List<int>.filled(512, 3));
      expect(await TipitakaDb.installedDatabaseFileExists(), isTrue);
      await TipitakaDb.deleteDatabase();
      expect(await TipitakaDb.installedDatabaseFileExists(), isFalse);
    });

    test('after delete, openReady does not re-seed the demo until restored',
        () async {
      await TipitakaDb.deleteDatabase();
      TipitakaDb.debugSetBundledAssetLoader((key) => sampleLoader());
      await expectLater(
        TipitakaDb.openReady(),
        throwsA(isA<TipitakaDatabaseException>()),
      );
      expect(await File(installedPath).exists(), isFalse,
          reason: 'the deleted database must not silently come back');
      await TipitakaDb.restoreBundledDemo();
      final db = await TipitakaDb.openReady();
      expect((await TipitakaDb.info(db)).isReady, isTrue);
    });
  });
}
