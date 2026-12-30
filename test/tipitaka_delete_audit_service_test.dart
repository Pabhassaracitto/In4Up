// TIPI-DB-DELETE-AUDIT-001 — service-level contract for deleting Tipiṭaka data.
//
// Owner report #412: tapping "delete Tipiṭaka database" appeared to do nothing.
// The service is where the lie was possible: `remove()` swallowed
// `FileSystemException`s, the UI always showed "deleted", and the sticky
// `.demo_disabled` marker was written AFTER the files were gone (a crash or a
// failed marker write let `openReady()` re-seed the bundled demo).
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
      // The marker lives next to the installed DB. If the folder is read-only
      // the marker cannot be written, and deleting files anyway would let
      // openReady() re-seed the bundled demo on the next open.
      await Process.run('chmod', ['555', appDir]);
      try {
        await expectLater(
          TipitakaDb.deleteDatabase(),
          throwsA(isA<TipitakaDatabaseException>()),
        );
        expect(await File(installedPath).exists(), isTrue,
            reason: 'no file may disappear before the deletion is recorded');
        expect(await File(markerPath).exists(), isFalse);
      } finally {
        await Process.run('chmod', ['755', appDir]);
      }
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
    test('removes demo rows', () async {
      final demoPath = p.join(sandbox.path, 'demo-only.sqlite');
      await _seedInstalled(demoPath, demoBook: true);
      final result = await TipitakaDb.purgeDemoData(destinationPath: demoPath);
      expect(result.removedBooks, 1);
      expect(result.removedSegments, greaterThan(0));
      final db = await databaseFactoryFfi.openDatabase(demoPath);
      expect(await TipitakaDb.hasDemoData(db), isFalse);
      await db.close();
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

  group('restoreBundledDemo — verified, serialized', () {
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
    });
  });
}
