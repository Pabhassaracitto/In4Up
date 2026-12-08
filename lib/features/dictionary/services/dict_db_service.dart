import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../models/dict_entry.dart';
import 'dict_database_platform.dart';

/// SQLite CRUD cho dictionary entries (DICT-001).
///
/// Import dùng WAL + transaction batch: từ điển lớn (vài trăm nghìn entry)
/// ghi nhanh hơn nhiều so với insert từng dòng.
class DictDbService {
  /// 1.37.0 regression: every lookup opened and closed a read-only SQLite
  /// connection. On Android that is the dominant cost for a large dictionary
  /// (schema parse + WAL recovery), so a word took seconds when several
  /// dictionaries were enabled. Keep a small LRU of read-only handles; writes
  /// and deletions explicitly invalidate their path first.
  static const int maxOpenReaders = 8;
  static final Map<String, _Reader> _readers = <String, _Reader>{};
  static int _readerOpenCount = 0;

  @visibleForTesting
  static int get debugReaderOpenCount => _readerOpenCount;

  @visibleForTesting
  static int get debugReaderCount => _readers.length;

  @visibleForTesting
  static Future<void> closeAllReaders() async {
    final readers = _readers.values.toList(growable: false);
    _readers.clear();
    for (final reader in readers) {
      try {
        final db = await reader.db;
        await db.close();
      } catch (_) {
        // A failed open or an already-closed handle is already unusable.
      }
    }
  }

  /// Drop the cached handle for [dbPath] before replacing or deleting the
  /// file. Closing is best-effort: the caller owns the filesystem operation.
  static Future<void> closeReader(String dbPath) async {
    final reader = _readers.remove(dbPath);
    if (reader == null) return;
    try {
      final db = await reader.db;
      await db.close();
    } catch (_) {
      // Ignore handles that never opened; the path is now uncached.
    }
  }

  static Future<Database> _openReader(String dbPath) async {
    _readerOpenCount++;
    try {
      return await openDatabase(dbPath, readOnly: true);
    } catch (_) {
      _readers.remove(dbPath);
      rethrow;
    }
  }

  /// Most-recently-used handle for [dbPath]. Re-inserting on a hit keeps the
  /// insertion order as an LRU list without a second bookkeeping map.
  static Future<Database> _reader(String dbPath) {
    final cached = _readers.remove(dbPath);
    if (cached != null) {
      _readers[dbPath] = cached;
      return cached.db;
    }
    final reader = _Reader(_openReader(dbPath));
    _readers[dbPath] = reader;
    while (_readers.length > maxOpenReaders) {
      final oldestKey = _readers.keys.first;
      final oldest = _readers.remove(oldestKey);
      if (oldest == null) continue;
      unawaited(oldest.db.then((db) => db.close()).catchError((_) {}));
    }
    return reader.db;
  }

  /// Warm the read-only handle while the user is still typing. Best-effort:
  /// a missing/corrupt dictionary must not turn screen open into an error.
  static Future<void> prewarm(String dbPath) async {
    ensureDictionaryDatabaseFactory();
    try {
      await _reader(dbPath);
    } catch (_) {
      // lookup() will surface the real error with its dictionary name.
    }
  }

  static Future<String> createDb(String dbPath) async {
    await closeReader(dbPath);
    ensureDictionaryDatabaseFactory();
    final db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE dict_entries (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            headword TEXT NOT NULL,
            definition TEXT NOT NULL,
            phonetic TEXT,
            audio_path TEXT,
            part_of_speech TEXT,
            dict_id TEXT NOT NULL
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_headword ON dict_entries(headword COLLATE NOCASE)',
        );
        await db.execute(
          'CREATE INDEX idx_dict_id ON dict_entries(dict_id)',
        );
      },
    );
    // WAL: import nhiều batch không block reader và giảm fsync.
    // (Ngoài onCreate — sqflite chạy onCreate trong transaction; và dùng
    // rawQuery vì PRAGMA journal_mode trả về dòng kết quả.)
    await db.rawQuery('PRAGMA journal_mode=WAL');
    await db.close();
    return dbPath;
  }

  static Future<int> insertBatch(
    String dbPath,
    List<Map<String, dynamic>> entries,
  ) async {
    if (entries.isEmpty) return 0;
    // sqflite is single-instance per path: a cached read-only handle would be
    // returned by openDatabase and reject the inserts. Writes are never on the
    // interactive lookup path, so closing here costs nothing user-visible.
    await closeReader(dbPath);
    ensureDictionaryDatabaseFactory();
    final db = await openDatabase(dbPath);
    try {
      final batch = db.batch();
      for (final entry in entries) {
        batch.insert('dict_entries', entry);
      }
      await batch.commit(noResult: true);
    } finally {
      await db.close();
    }
    return entries.length;
  }

  /// Index-only presence check for contextual phrase suggestions. It does not
  /// materialize definitions or follow redirects; the full lookup does that
  /// after the user chooses a suggestion.
  static Future<bool> containsHeadword(String dbPath, String word) async {
    ensureDictionaryDatabaseFactory();
    final db = await _reader(dbPath);
    final rows = await db.query('dict_entries', columns: ['headword'],
        where: 'headword = ? COLLATE NOCASE', whereArgs: [word], limit: 1);
    return rows.isNotEmpty;
  }

  static Future<List<DictEntry>> lookup(String dbPath, String word, {int limit = 10}) async {
    ensureDictionaryDatabaseFactory();
    final db = await _reader(dbPath);
    final maps = await db.query(
      'dict_entries',
      where: 'headword = ? COLLATE NOCASE',
      whereArgs: [word],
      orderBy: 'id ASC',
      limit: limit,
    );
    return maps.map((m) => DictEntry.fromMap(m)).toList();
  }

  static Future<List<DictEntry>> lookupPrefix(
    String dbPath,
    String prefix, {
    int limit = 10,
  }) async {
    ensureDictionaryDatabaseFactory();
    final db = await _reader(dbPath);
    final maps = await db.query(
      'dict_entries',
      where: 'headword LIKE ? COLLATE NOCASE',
      whereArgs: ['$prefix%'],
      limit: limit,
    );
    return maps.map((m) => DictEntry.fromMap(m)).toList();
  }

  static Future<void> deleteDb(String dbPath) async {
    await closeReader(dbPath);
    ensureDictionaryDatabaseFactory();
    await deleteDatabase(dbPath);
  }
}

class _Reader {
  _Reader(this.db);
  final Future<Database> db;
}
