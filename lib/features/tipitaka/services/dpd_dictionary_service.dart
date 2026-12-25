import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../../dictionary/services/dict_database_platform.dart';

/// Read-only, opt-in integration for the official Digital Pāḷi Dictionary DB.
/// The licensed database is downloaded by the user and is never bundled.
class DpdDictionaryService {
  DpdDictionaryService._();

  static final DpdDictionaryService instance = DpdDictionaryService._();

  static const String releaseVersion = 'v0.4.20261124';
  static const String archiveUrl =
      'https://github.com/digitalpalidictionary/dpd-db/releases/download/'
      '$releaseVersion/dpd-mobile-db.zip';
  static const String archiveSha256 =
      '3f37f523b79c055d4c171a8d3cfa1f54731012041343e3a1c199b580cf304f09';
  static const String license = 'CC BY-NC-SA 4.0';
  static const int downloadSizeBytes = 205847987; // GitHub release asset size
  static const int estimatedInstalledBytes = 1100000000; // upstream DB estimate

  static Database? _db;
  static String? _dbPath;
  static Future<void>? _installing;

  Future<String> _installedPath() async {
    final support = await getApplicationSupportDirectory();
    return p.join(support.path, 'in4up', 'dpd', 'dpd-mobile.db');
  }

  Future<bool> isInstalled() async {
    final path = await _installedPath();
    final file = File(path);
    return await file.exists() && await file.length() > 0;
  }

  Future<String?> installedVersion() async {
    final path = await _installedPath();
    if (!await File(path).exists()) return null;
    try {
      final db = await _open(path);
      final rows = await db.query(
        'db_info',
        columns: const ['value'],
        where: 'key = ?',
        whereArgs: const ['dpd_release_version'],
        limit: 1,
      );
      return rows.isEmpty ? null : rows.first['value']?.toString();
    } catch (_) {
      return null;
    }
  }

  /// Install/replace the pinned official release. Download, checksum, archive
  /// extraction, and schema verification all happen before the active file is
  /// swapped, so an interrupted update leaves the previous DB usable.
  Future<void> install({
    void Function(double progress, String message)? onProgress,
  }) async {
    final active = _installing;
    if (active != null) return active;
    final task = _install(onProgress: onProgress);
    _installing = task;
    try {
      await task;
    } finally {
      _installing = null;
    }
  }

  Future<void> _install({
    void Function(double progress, String message)? onProgress,
  }) async {
    final path = await _installedPath();
    final parent = Directory(p.dirname(path));
    await parent.create(recursive: true);
    // Keep the candidate beside the active DB so the final rename is atomic
    // even when the OS temp directory is mounted on a different filesystem.
    final candidatePath = '$path.installing';
    final staleCandidate = File(candidatePath);
    if (await staleCandidate.exists()) await staleCandidate.delete();
    final stagingDir = await Directory.systemTemp.createTemp('in4up_dpd_');
    final archivePath = p.join(stagingDir.path, 'dpd-mobile-db.zip');
    final partPath = '$archivePath.part';
    try {
      onProgress?.call(0.02, 'Connecting to the official DPD release…');
      final client = http.Client();
      try {
        final uri = Uri.parse(archiveUrl);
        final response = await client
            .send(http.Request('GET', uri))
            .timeout(const Duration(minutes: 3));
        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw HttpException('DPD download failed (HTTP ${response.statusCode}).', uri: uri);
        }
        final output = File(partPath).openWrite();
        var received = 0;
        try {
          await for (final chunk in response.stream) {
            output.add(chunk);
            received += chunk.length;
            final total = response.contentLength;
            final fraction = total == null || total <= 0
                ? 0.0
                : (received / total).clamp(0.0, 1.0).toDouble();
            onProgress?.call(
              0.04 + fraction * 0.62,
              'Downloading DPD… ${_mib(received)}'
                  '${total == null ? '' : '/${_mib(total)}'} MiB',
            );
          }
        } finally {
          await output.close();
        }
      } finally {
        client.close();
      }
      await File(partPath).rename(archivePath);

      onProgress?.call(0.68, 'Verifying the download…');
      final actualHash = await sha256.bind(File(archivePath).openRead()).first;
      if (actualHash.toString() != archiveSha256) {
        throw const FormatException('The DPD archive checksum did not match.');
      }

      onProgress?.call(0.71, 'Extracting the dictionary…');
      await _extractDatabase(archivePath, candidatePath);
      onProgress?.call(0.90, 'Checking the DPD database…');
      await _verifyDatabase(candidatePath);

      await _closeDatabase();
      final current = File(path);
      final backupPath = '$path.previous';
      if (await File(backupPath).exists()) await File(backupPath).delete();
      final hadCurrent = await current.exists();
      if (hadCurrent) await current.rename(backupPath);
      try {
        await File(candidatePath).rename(path);
      } catch (_) {
        if (hadCurrent && await File(backupPath).exists()) {
          await File(backupPath).rename(path);
        }
        rethrow;
      }
      if (await File(backupPath).exists()) await File(backupPath).delete();
      onProgress?.call(1, 'DPD is ready for offline lookup.');
    } finally {
      try {
        if (await File(candidatePath).exists()) await File(candidatePath).delete();
      } catch (_) {}
      try {
        if (await stagingDir.exists()) await stagingDir.delete(recursive: true);
      } catch (_) {}
    }
  }

  Future<void> _extractDatabase(String zipPath, String targetPath) =>
      Isolate.run(() => _extractDpdArchiveDatabase(zipPath, targetPath));

  Future<void> _verifyDatabase(String path) async {
    ensureDictionaryDatabaseFactory();
    final db = await openDatabase(path, readOnly: true, singleInstance: false);
    try {
      for (final table in const ['lookup', 'dpd_headwords', 'db_info']) {
        final rows = await db.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
          [table],
        );
        if (rows.isEmpty) throw FormatException('Not a supported DPD database: missing $table.');
      }
      final lookupColumns = await db.rawQuery('PRAGMA table_info(lookup)');
      final headwordColumns = await db.rawQuery('PRAGMA table_info(dpd_headwords)');
      final lookupNames = lookupColumns.map((row) => row['name']).toSet();
      final headwordNames = headwordColumns.map((row) => row['name']).toSet();
      if (!lookupNames.containsAll(const {'lookup_key', 'headwords'}) ||
          !headwordNames.containsAll(const {
            'id', 'lemma_1', 'pos', 'meaning_1', 'meaning_2', 'meaning_lit'
          })) {
        throw const FormatException('The DPD schema is not compatible with this app.');
      }
    } finally {
      await db.close();
    }
  }

  Future<Database> _open(String path) async {
    ensureDictionaryDatabaseFactory();
    if (_db != null && _dbPath == path) return _db!;
    await _closeDatabase();
    _db = await openDatabase(path, readOnly: true, singleInstance: false);
    _dbPath = path;
    return _db!;
  }

  Future<void> _closeDatabase() async {
    final db = _db;
    _db = null;
    _dbPath = null;
    if (db != null) await db.close();
  }

  Future<List<DpdDictionaryEntry>> lookup(String word) async {
    final query = normalizeDpdQuery(word);
    if (query.isEmpty) return const [];
    final path = await _installedPath();
    if (!await File(path).exists()) return const [];
    final db = await _open(path);
    final keys = dpdLookupCandidates(query);
    final keyMarks = List.filled(keys.length, '?').join(',');
    final lookups = await db.rawQuery(
      'SELECT lookup_key, headwords FROM lookup '
      'WHERE lookup_key IN ($keyMarks) ORDER BY lookup_key',
      keys,
    );
    final ids = <int>[];
    for (final row in lookups) {
      ids.addAll(parseDpdHeadwordIds(row['headwords']));
    }
    final uniqueIds = ids.toSet().toList(growable: false);
    if (uniqueIds.isEmpty) return const [];
    final marks = List.filled(uniqueIds.length, '?').join(',');
    final senses = await db.rawQuery(
      'SELECT id, lemma_1, pos, meaning_1, meaning_2, meaning_lit '
      'FROM dpd_headwords WHERE id IN ($marks)',
      uniqueIds,
    );
    final byId = <int, Map<String, Object?>>{
      for (final row in senses)
        if (row['id'] is num) (row['id'] as num).toInt(): row,
    };
    final entries = <DpdDictionaryEntry>[];
    for (final id in uniqueIds) {
      final row = byId[id];
      if (row == null) continue;
      final entry = DpdDictionaryEntry.fromMap(row);
      if (entry.meaning.isNotEmpty) entries.add(entry);
    }
    return entries;
  }

  Future<void> uninstall() async {
    await _closeDatabase();
    final path = await _installedPath();
    for (final suffix in ['', '-wal', '-shm']) {
      final file = File('$path$suffix');
      if (await file.exists()) await file.delete();
    }
  }

  static String _mib(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(0);
}

@immutable
class DpdDictionaryEntry {
  const DpdDictionaryEntry({
    required this.lemma,
    required this.partOfSpeech,
    required this.meaning,
  });

  final String lemma;
  final String partOfSpeech;
  final String meaning;

  factory DpdDictionaryEntry.fromMap(Map<String, Object?> row) {
    final first = _cleanDpdMeaning(row['meaning_1']?.toString() ?? '');
    final fallback = _cleanDpdMeaning(row['meaning_2']?.toString() ?? '');
    final literal = _cleanDpdMeaning(row['meaning_lit']?.toString() ?? '');
    var meaning = first.isNotEmpty ? first : fallback;
    if (literal.isNotEmpty && !(meaning.contains('; lit.'))) {
      meaning = meaning.isEmpty ? 'lit. $literal' : '$meaning; lit. $literal';
    }
    return DpdDictionaryEntry(
      lemma: row['lemma_1']?.toString() ?? '',
      partOfSpeech: row['pos']?.toString() ?? '',
      meaning: meaning,
    );
  }
}

String normalizeDpdQuery(String input) {
  final runes = input.trim().toLowerCase().runes.toList(growable: false);
  const punctuation = "\"'`“”‘’.,;:!?()[]{}<>…—–-";
  var start = 0;
  var end = runes.length;
  while (start < end &&
      (punctuation.runes.contains(runes[start]) ||
          runes[start] == 0x20 || runes[start] == 0x09)) {
    start++;
  }
  while (end > start &&
      (punctuation.runes.contains(runes[end - 1]) ||
          runes[end - 1] == 0x20 || runes[end - 1] == 0x09)) {
    end--;
  }
  final normalized = String.fromCharCodes(runes.sublist(start, end));
  if (normalized.isEmpty || normalized.contains(RegExp(r'\s'))) return '';
  return normalized;
}

List<String> dpdLookupCandidates(String query) {
  final keys = <String>{query};
  if (query.contains('ṃ')) keys.add(query.replaceAll('ṃ', 'ṁ'));
  if (query.contains('ṁ')) keys.add(query.replaceAll('ṁ', 'ṃ'));
  return keys.toList(growable: false);
}

List<int> parseDpdHeadwordIds(Object? raw) {
  if (raw is! String || raw.isEmpty) return const [];
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return const [];
    return decoded.whereType<num>().map((value) => value.toInt()).where((id) => id > 0).toList(growable: false);
  } catch (_) {
    return const [];
  }
}

String _cleanDpdMeaning(String input) {
  final value = input.trim();
  if (value.isEmpty || RegExp(r'^-+$').hasMatch(value)) return '';
  return value;
}

void _extractDpdArchiveDatabase(String zipPath, String targetPath) {
  final input = InputFileStream(zipPath);
  try {
    final archive = ZipDecoder().decodeStream(input, verify: true);
    ArchiveFile? databaseFile;
    for (final entry in archive) {
      if (!entry.isFile) continue;
      // Only accept the expected basename and write to a controlled staging
      // path; archive paths can never choose a destination (zip-slip defense).
      final basename = p.basename(entry.name.replaceAll('\\', '/'));
      if (basename == 'dpd-mobile.db') {
        databaseFile = entry;
        break;
      }
    }
    if (databaseFile == null) {
      throw const FormatException('The archive does not contain dpd-mobile.db.');
    }
    final output = OutputFileStream(targetPath);
    try {
      databaseFile.writeContent(output);
    } finally {
      output.closeSync();
    }
  } finally {
    input.closeSync();
  }
}
