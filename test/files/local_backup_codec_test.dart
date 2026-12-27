// test/files/local_backup_codec_test.dart — BACKUP-LOCAL-SAFE-001 · THƯ-33
//
// Máy bắt thuần VM cho sao lưu cục bộ an toàn (không cần Flutter binding):
//   1. Round-trip xuất → giải mã → nội dung từ/cụm, SM-2, chủ đề, cài đặt.
//   2. Loại trừ bí mật: khoá API / token / auth / đường dẫn tệp cá nhân KHÔNG
//      bao giờ xuất hiện trong tệp, kể cả khi đầu vào có chứa.
//   3. Trùng ID + sửa từ giữa hai lần xuất ⇒ phát hiện xung đột, kế hoạch gộp
//      chỉ thêm id mới, 0 xoá, 0 ghi đè, không áp dụng (preview-only).
//   4. Tệp hỏng / UTF-8 lỗi / định dạng lạ / phiên bản lạ / phần lạ / sửa dấu
//      vân tay / quá 8 MiB ⇒ từ chối có mã lỗi rõ, không crash.
//   5. Idempotency (đọc lại sau restart cho cùng một kết quả).
//   6. Bất biến nguồn: không gọi mạng, không ghi/xoá Hive khi xem trước,
//      mọi chuỗi chrome mới đều có bản English (Rule #5 AGENTS.md).

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/backup/services/local_backup_restore.dart';
import 'package:in4up/features/backup/services/local_backup_service.dart';
import 'package:in4up/features/backup/services/local_backup_schema.dart';
import 'package:in4up/features/backup/services/local_backup_write_gate.dart';

const String _kSourceSchema =
    'lib/features/backup/services/local_backup_schema.dart';
const String _kSourceService =
    'lib/features/backup/services/local_backup_service.dart';
const String _kSourceScreen =
    'lib/features/backup/screens/local_backup_screen.dart';

String _read(String path) => File(path).readAsStringSync();

Map<String, String> _localSnapshot(LocalBackupEnvelope envelope) {
  final snapshot = <String, String>{};
  for (final entry in envelope.sections.entries) {
    for (final record in entry.value) {
      snapshot['${entry.key}:${record.id}'] = record.canonicalJson;
    }
  }
  return snapshot;
}

Map<String, Map<String, String>> _localSectionsFromSnapshot(
  Map<String, String> flat,
) {
  final sections = <String, Map<String, String>>{};
  flat.forEach((key, canonical) {
    final sep = key.indexOf(':');
    final section = key.substring(0, sep);
    final id = key.substring(sep + 1);
    sections.putIfAbsent(section, () => <String, String>{})[id] = canonical;
  });
  return sections;
}

Map<String, Map<String, String>> _sampleRawSections({
  String meaning = 'meaning one',
}) {
  return <String, Map<String, String>>{
    'vocabulary_v2': <String, String>{
      'word-1': jsonEncode(<String, Object?>{
        'id': 'word-1',
        'word': 'metta',
        'meaning': meaning,
        'language': 'pi',
        'topics': <String>['dhamma'],
        'understandData': <String, Object?>{
          'score': 0.6,
          'easeFactor': 2.5,
          'totalReviews': 3,
          'correctReviews': 2,
        },
        'listenData': <String, Object?>{'score': 0.0},
        'readData': <String, Object?>{'score': 0.0},
      }),
      'word-2': jsonEncode(<String, Object?>{
        'id': 'word-2',
        'word': 'karuna',
        'meaning': 'compassion',
        'language': 'pi',
        'topics': <String>['dhamma'],
      }),
    },
    'vocabulary_meta': <String, String>{
      'custom_topics': jsonEncode(<String>['dhamma', 'family']),
    },
  };
}

void main() {
  group('BACKUP-LOCAL-SAFE-001 — lõi sao lưu thuần', () {
    test('round-trip: từ/cụm, 3 chiều SM-2, chủ đề và cài đặt được phép', () {
      final envelope = LocalBackupBuilder(
        now: DateTime.utc(2026, 12, 23),
      ).build(
        rawSections: _sampleRawSections(),
        rawSettings: <String, Object?>{
          'font_size': 18.0,
          'reader_line_height': 1.6,
          'shell_compact_mode': true,
        },
      );
      final encoded = envelope.encode();
      final decoded = decodeLocalBackup(Uint8List.fromList(utf8.encode(encoded)));

      expect(decoded.isOk, isTrue, reason: '${decoded.failure}');
      final restored = decoded.envelope!;
      expect(restored.version, kLocalBackupVersion);
      expect(restored.createdAt, DateTime.utc(2026, 12, 23));
      expect(restored.totalRecords, 5);
      final words = restored.sections['vocabulary_v2']!;
      expect(words.length, 2);
      final first = words.firstWhere((r) => r.id == 'word-1');
      expect(first.data['word'], 'metta');
      expect((first.data['understandData'] as Map)['totalReviews'], 3);
      expect(first.data['topics'], ['dhamma']);
      expect(restored.sections['safe_settings']!.length, 3);
      expect(
        restored.sections['safe_settings']!.firstWhere((r) => r.id == 'font_size')
            .data['value'],
        18.0,
      );
    });

    test('secret: API key, token, auth và đường dẫn tệp riêng KHÔNG vào tệp', () {
      const secret = 'AIzaSyDUMMYSECRETKEY0123456789ABCD';
      const bearer = 'Bearer eyJhbGciOiJIUzI1NiJ9.dummypayload.signature123';
      final envelope = LocalBackupBuilder().build(
        rawSections: <String, Map<String, String>>{
          'vocabulary_v2': <String, String>{
            'word-1': jsonEncode(<String, Object?>{
              'id': 'word-1',
              'word': 'token', // giá trị từ vựng hợp lệ, KHÔNG phải bí mật
              'meaning': 'a mark or sign',
            }),
            'word-secret': jsonEncode(<String, Object?>{
              'id': 'word-secret',
              'word': 'khoá bí mật',
              'api_key': secret,
            }),
            'firebase_refresh_token': jsonEncode(<String, Object?>{
              'id': 'firebase_refresh_token',
              'value': bearer,
            }),
          },
        },
        rawSettings: <String, Object?>{
          'font_size': 18.0,
          'api_key': secret,
          'auth_token': bearer,
          'last_audio_path': '/home/alice/private/audio.mp3',
          'ai_provider_api_key': secret,
        },
      );
      final encoded = envelope.encode();
      expect(encoded, isNot(contains(secret)));
      expect(encoded, isNot(contains('eyJhbGciOiJIUzI1NiJ9')));
      expect(encoded, isNot(contains('/home/alice/private/audio.mp3')));
      expect(encoded, isNot(contains('"api_key":')));
      expect(encoded, isNot(contains('auth_token')));
      expect(envelope.skippedRecords, greaterThan(0));
      // Từ có nghĩa là "token" vẫn được giữ nguyên.
      final words = envelope.sections['vocabulary_v2']!;
      expect(words.length, 1);
      expect(words.single.data['word'], 'token');
      expect(words.single.data.containsKey('api_key'), isFalse);
    });

    test('giải mã từ chối tệp có khoá bí mật đã chèn vào cài đặt', () {
      final envelope = LocalBackupBuilder().build(
        rawSections: _sampleRawSections(),
        rawSettings: <String, Object?>{'font_size': 18.0},
      );
      final json = envelope.toJson();
      (json['sections'] as Map)['safe_settings'] = <Object?>[
        <String, Object?>{
          'id': 'font_size',
          'data': <String, Object?>{
            'key': 'font_size',
            'value': 'Bearer abcdefghijklmnopqrstuvwx',
          },
        },
      ];
      // Dấu vân tay không khớp ⇒ trước hết bị chặn bởi fingerprint;
      // một tệp hợp lệ về dấu vân tay nhưng chứa token thì bị chặn bởi secret.
      final tampered = decodeLocalBackup(
        Uint8List.fromList(utf8.encode(jsonEncode(json))),
      );
      expect(tampered.isOk, isFalse);
      expect(tampered.failure!.code, isNot(LocalBackupFailureCode.secretDetected));

      final record = LocalBackupRecord(
        id: 'font_size',
        data: <String, Object?>{
          'key': 'font_size',
          'value': 'Bearer abcdefghijklmnopqrstuvwx',
        },
        fingerprint: '',
      );
      final withSecret = LocalBackupEnvelope(
        version: kLocalBackupVersion,
        createdAt: DateTime.utc(2026),
        sections: <String, List<LocalBackupRecord>>{
          LocalBackupSection.safeSettings.id: [
            LocalBackupRecord(
              id: record.id,
              data: record.data,
              fingerprint: fingerprintOf(record.data),
            ),
          ],
        },
      );
      final rejected = decodeLocalBackup(
        Uint8List.fromList(utf8.encode(withSecret.encode())),
      );
      expect(rejected.failure?.code, LocalBackupFailureCode.secretDetected);
    });

    test('trùng ID + sửa từ ⇒ báo xung đột, không xoá / không ghi đè', () {
      final before = LocalBackupBuilder().build(
        rawSections: _sampleRawSections(meaning: 'meaning one'),
        rawSettings: <String, Object?>{'font_size': 18.0},
      );
      final localSections = _localSectionsFromSnapshot(_localSnapshot(before));

      final incoming = LocalBackupBuilder().build(
        rawSections: <String, Map<String, String>>{
          ..._sampleRawSections(meaning: 'EDITED meaning'),
          'vocabulary_v2': <String, String>{
            ..._sampleRawSections(meaning: 'EDITED meaning')['vocabulary_v2']!,
            'word-3': jsonEncode(<String, Object?>{
              'id': 'word-3',
              'word': 'panna',
              'meaning': 'wisdom',
            }),
          },
        },
        rawSettings: <String, Object?>{'font_size': 18.0},
      );

      final preview = buildLocalBackupPreview(
        envelope: incoming,
        localSections: localSections,
      );
      expect(preview.newIds, contains('vocabulary_v2:word-3'));
      expect(preview.conflicts.length, 1);
      expect(preview.conflicts.single.id, 'word-1');
      expect(preview.identicalIds, contains('vocabulary_v2:word-2'));
      expect(preview.restoreWriteEnabled, isFalse);

      final plan = buildConservativeMergePlan(
        envelope: incoming,
        localSections: localSections,
      );
      expect(plan.additiveOnly.map((r) => r.id), ['word-3']);
      expect(plan.conflicts.length, 1);
      expect(plan.deletions, 0);
      expect(plan.overwrites, 0);
      expect(plan.canApply, isTrue); // chỉ thêm id mới, có rollback khi áp dụng
    });

    test('tệp hỏng / lạ / quá lớn bị từ chối đúng mã', () {
      expect(
        decodeLocalBackup(Uint8List.fromList([0xFF, 0xFE, 0xFD])).failure?.code,
        LocalBackupFailureCode.invalidUtf8,
      );
      expect(
        decodeLocalBackup(Uint8List.fromList(utf8.encode('not json')))
            .failure
            ?.code,
        LocalBackupFailureCode.invalidJson,
      );
      expect(
        decodeLocalBackup(Uint8List.fromList(utf8.encode('[]'))).failure?.code,
        LocalBackupFailureCode.malformedEnvelope,
      );
      expect(
        decodeLocalBackup(Uint8List.fromList(utf8.encode('{"format":"other"}')))
            .failure
            ?.code,
        LocalBackupFailureCode.unsupportedFormat,
      );
      expect(
        decodeLocalBackup(
          Uint8List.fromList(
            utf8.encode(jsonEncode(<String, Object?>{
              'format': kLocalBackupFormat,
              'version': kLocalBackupVersion + 99,
              'sections': <String, Object?>{},
            })),
          ),
        ).failure?.code,
        LocalBackupFailureCode.unsupportedVersion,
      );
      expect(
        decodeLocalBackup(
          Uint8List.fromList(
            utf8.encode(jsonEncode(<String, Object?>{
              'format': kLocalBackupFormat,
              'version': kLocalBackupVersion,
              'sections': <String, Object?>{'unknown_box': <Object?>[]},
            })),
          ),
        ).failure?.code,
        LocalBackupFailureCode.unknownSection,
      );
      final tooLarge = Uint8List(kMaxLocalBackupBytes + 1);
      expect(
        decodeLocalBackup(tooLarge).failure?.code,
        LocalBackupFailureCode.tooLarge,
      );
    });

    test('sửa dấu vân tay bị phát hiện (không tin dữ liệu đã bị thay)', () {
      final envelope = LocalBackupBuilder().build(
        rawSections: _sampleRawSections(),
        rawSettings: const <String, Object?>{},
      );
      final json = envelope.toJson();
      final first = (json['sections'] as Map)['vocabulary_v2'] as List;
      (first.first as Map)['fingerprint'] = '0:deadbeef';
      final result = decodeLocalBackup(
        Uint8List.fromList(utf8.encode(jsonEncode(json))),
      );
      expect(result.failure?.code, LocalBackupFailureCode.fingerprintMismatch);
    });

    test('restart/idempotency: giải mã & xem trước lặp lại cho cùng kết quả', () {
      final envelope = LocalBackupBuilder().build(
        rawSections: _sampleRawSections(),
        rawSettings: <String, Object?>{'font_size': 18.0},
      );
      final bytes = Uint8List.fromList(utf8.encode(envelope.encode()));
      final local = _localSectionsFromSnapshot(
        _localSnapshot(
          LocalBackupBuilder().build(
            rawSections: _sampleRawSections(meaning: 'old meaning'),
            rawSettings: const <String, Object?>{},
          ),
        ),
      );
      final a = buildLocalBackupPreview(
        envelope: decodeLocalBackup(bytes).envelope!,
        localSections: local,
      );
      final b = buildLocalBackupPreview(
        envelope: decodeLocalBackup(bytes).envelope!,
        localSections: local,
      );
      expect(a.newIds, b.newIds);
      expect(a.identicalIds, b.identicalIds);
      expect(a.conflicts.length, b.conflicts.length);
      expect(a.conflicts.single.incomingFingerprint,
          b.conflicts.single.incomingFingerprint);
    });

    test('bất biến nguồn: không mạng, không xoá sạch kho Hive', () {
      final service = _read(_kSourceService);
      expect(service, isNot(contains('HttpClient')));
      expect(service, isNot(contains("package:http/")));
      expect(service, isNot(contains('Firebase')));
      // Ghi Hive chỉ xảy ra trong `HiveLocalBackupTarget` khi người dùng xác
      // nhận khôi phục; đường xuất/xem trước không gọi mạng hay xoá dữ liệu.
      expect(service, isNot(contains('.clear(')));

      final schema = _read(_kSourceSchema);
      expect(schema, isNot(contains("import 'dart:io'")));
      expect(schema, isNot(contains("import 'package:flutter/")));
    });

    test('loại trừ ghi đồng thời: mọi luồng ghi vào 5 kho được phép đều đi qua LocalBackupWriteGate', () {
      const targets = <String>[
        'vocabulary_v2',
        'concept_nodes_v1',
        'saved_words',
        'vocabulary_meta',
        'settings',
      ];
      final gate = _read(
        'lib/features/backup/services/local_backup_write_gate.dart',
      );
      expect(gate, contains('Future<T> run<T>'));
      final service = _read(_kSourceService);
      expect(service, contains('LocalBackupWriteGate.instance.runRestore'));
      expect(service, contains('putIfAbsent'));
      expect(service, contains('deleteIfMatches'));

      // Toàn bộ luồng ghi đã biết vào 5 kho này phải đi qua cổng khoá chung.
      for (final path in <String>[
        'lib/providers/vocabulary_provider.dart',
        'lib/services/storage_service.dart',
        'lib/services/vocab_sync_service.dart',
      ]) {
        expect(_read(path), contains('LocalBackupWriteGate.instance'),
            reason: 'Thiếu cổng khoá tại $path');
      }

      // Không có lời ghi Hive.box(<tên kho>) trực tiếp nào bỏ qua cổng.
      final unguarded = <String>[];
      for (final entity in Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()) {
        if (!entity.path.endsWith('.dart')) continue;
        final src = entity.readAsStringSync();
        if (src.contains('LocalBackupWriteGate.instance')) continue;
        for (final target in targets) {
          final direct = RegExp(
            r"Hive\.box(?:<[^>]+>)?\(\s*'" +
                target +
                r"'\s*\)\s*\.(put|delete|clear)\(",
          );
          if (direct.hasMatch(src)) unguarded.add(entity.path);
        }
      }
      expect(unguarded, isEmpty,
          reason: 'Ghi trực tiếp bỏ qua cổng khoá: $unguarded');
    });

    test('Rule #5: mọi chuỗi chrome mới đều có English override', () {
      final screen = _read(_kSourceScreen);
      final overrides =
          jsonDecode(_read('tool/legacy_ui_english_overrides.json'))
              as Map<String, dynamic>;
      final literals = RegExp(r"context\.uiText\(\s*'([^']+)'")
          .allMatches(screen)
          .map((m) => m.group(1)!)
          .toList();
      expect(literals.length, greaterThan(10));
      final missing = literals
          .where((text) => !text.contains(r'${') && !overrides.containsKey(text))
          .toList();
      expect(missing, isEmpty, reason: 'Thiếu English override: $missing');
    });
  });
  _restoreTests();
  _writeGateTests();
}

/// Bộ nhớ giả cho khôi phục: không đụng Hive thật, mô phỏng được tác vụ khác,
/// gián đoạn và khởi động lại.
class _MemoryTarget implements LocalBackupTarget {
  final Map<String, Object?> store = <String, Object?>{};
  String? failOnKey;
  bool failFlush = false;
  int flushCount = 0;

  String _key(String section, String id) => '$section:$id';

  @override
  Future<bool> contains(String section, String id) async =>
      store.containsKey(_key(section, id));

  @override
  Future<Object?> read(String section, String id) async =>
      store[_key(section, id)];

  @override
  Future<bool> putIfAbsent(String section, String id, Object? value) async {
    final key = _key(section, id);
    if (key == failOnKey) throw const FileSystemException('simulated failure');
    // Kiểm tra + ghi LIỀN NHAU, không await ở giữa — mô phỏng vùng khoá của
    // `LocalBackupWriteGate` / `Hive.keystore.beginTransaction`.
    if (store.containsKey(key)) return false;
    store[key] = value;
    return true;
  }

  @override
  Future<bool> deleteIfMatches(
    String section,
    String id,
    String expectedFingerprint,
  ) async {
    final key = _key(section, id);
    if (!store.containsKey(key)) return false;
    if (storedValueFingerprint(store[key]) != expectedFingerprint) return false;
    // Kiểm tra + xoá LIỀN NHAU, không await ở giữa.
    store.remove(key);
    return true;
  }

  @override
  Future<void> flush() async {
    flushCount++;
    if (failFlush) throw const FileSystemException('simulated flush failure');
  }
}

/// Nhật ký giả để tái hiện lỗi đọc/ghi/xoá ở từng điểm (fail-before/pass-after).
class _FaultyJournalStore implements LocalRestoreJournalStore {
  String? contents;
  bool failRead = false;
  bool failWrite = false;
  bool failDelete = false;
  int writeCount = 0;
  int deleteCount = 0;

  @override
  Future<String?> read() async {
    if (failRead) throw const FileSystemException('journal read failed');
    return contents;
  }

  @override
  Future<void> write(String value) async {
    if (failWrite) throw const FileSystemException('journal write failed');
    writeCount++;
    contents = value;
  }

  @override
  Future<bool> delete() async {
    if (failDelete) throw const FileSystemException('journal delete failed');
    deleteCount++;
    contents = null;
    return true;
  }
}

void _seedLocal(_MemoryTarget target, Map<String, Map<String, String>> sections) {
  sections.forEach((section, records) {
    records.forEach((id, raw) {
      final decoded = jsonDecode(raw);
      // `vocabulary_meta` lưu trực tiếp JSON list trong box; `vocabulary_v2`
      // lưu JSON map. Chỉ `safe_settings` cần tách lấy `value`.
      target.store['$section:$id'] = section == 'safe_settings' &&
              decoded is Map<String, Object?>
          ? decoded['value']
          : raw;
    });
  });
}

void _restoreTests() {
  group('BACKUP-LOCAL-SAFE-001 — khôi phục chỉ thêm mới, fail-closed', () {
    late Directory tempDir;

    setUp(() => tempDir = Directory.systemTemp.createTempSync('in4up_backup_'));
    tearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    LocalBackupEnvelope _decodeOrFail(List<int> bytes) {
      final decoded = decodeLocalBackup(Uint8List.fromList(bytes));
      expect(decoded.isOk, isTrue, reason: '${decoded.failure}');
      return decoded.envelope!;
    }

    LocalRestoreConfirmation _ticket(
      LocalBackupEnvelope envelope,
      LocalBackupPreview preview,
    ) =>
        buildRestoreConfirmation(envelope: envelope, preview: preview);

    test('round-trip production: xuất → giải mã → preview → áp dụng → idempotent', () async {
      final local = _MemoryTarget();
      _seedLocal(local, _sampleRawSections(meaning: 'old meaning'));
      local.store['safe_settings:font_size'] = 16.0;

      final exported = LocalBackupBuilder(now: DateTime.utc(2026, 12, 25)).build(
        rawSections: <String, Map<String, String>>{
          ..._sampleRawSections(meaning: 'edited meaning'),
          'vocabulary_v2': <String, String>{
            ..._sampleRawSections(meaning: 'edited meaning')['vocabulary_v2']!,
            'word-3': jsonEncode(<String, Object?>{
              'id': 'word-3', 'word': 'panna', 'meaning': 'wisdom',
            }),
          },
        },
        rawSettings: const <String, Object?>{
          'font_size': 18.0,
          'reader_line_height': 1.6,
          'api_key': 'MUST_NOT_APPEAR',
        },
      );
      final bytes = utf8.encode(exported.encode());
      expect(utf8.decode(bytes), isNot(contains('MUST_NOT_APPEAR')));

      final envelope = _decodeOrFail(bytes);
      final preview = buildLocalBackupPreview(
        envelope: envelope,
        localSections: <String, Map<String, String>>{
          'vocabulary_v2': <String, String>{
            'word-1': canonicalJsonEncode(
              jsonDecode(local.store['vocabulary_v2:word-1'] as String)
                  as Map<String, Object?>,
            ),
            'word-2': canonicalJsonEncode(
              jsonDecode(local.store['vocabulary_v2:word-2'] as String)
                  as Map<String, Object?>,
            ),
          },
          'safe_settings': <String, String>{
            'font_size': canonicalJsonEncode(<String, Object?>{
              'key': 'font_size', 'value': 16.0,
            }),
          },
        },
      );
      expect(preview.restoreWriteEnabled, isFalse);
      expect(
        preview.newIds,
        containsAll(<String>[
          'vocabulary_v2:word-3',
          'safe_settings:reader_line_height',
        ]),
      );
      expect(preview.conflicts.length, 2);
      final plan = buildConservativeMergePlan(
        envelope: envelope,
        localSections: const <String, Map<String, String>>{},
      );
      expect(plan.canApply, isTrue);
      expect(plan.deletions, 0);
      expect(plan.overwrites, 0);

      final service = LocalBackupService(
        restoreTarget: local,
        journalDirectory: tempDir,
      );
      final ticket = _ticket(envelope, preview);
      final result = await service.applyConfirmation(ticket);
      expect(result.isOk, isTrue, reason: '${result.failure}');
      // `custom_topics` đã có trên máy ⇒ bị bỏ qua; chỉ 2 id mới được thêm.
      expect(result.appliedCount, 2);
      expect(result.skippedCount, greaterThanOrEqualTo(1));
      expect(local.store['vocabulary_v2:word-1'], contains('old meaning'));
      expect(local.store['safe_settings:font_size'], 16.0); // không ghi đè
      expect(local.store['safe_settings:reader_line_height'], 1.6);
      expect(local.store.containsKey('safe_settings:api_key'), isFalse);
      expect(
        File('${tempDir.path}/in4up_restore_journal.json').existsSync(),
        isFalse,
      );

      // Áp dụng lại lần 2 ⇒ không thêm trùng, không ghi đè
      final second = await service.applyConfirmation(
        _ticket(
          envelope,
          buildLocalBackupPreview(
            envelope: envelope,
            localSections: <String, Map<String, String>>{
              'vocabulary_v2': <String, String>{
                for (final id in ['word-1', 'word-2', 'word-3'])
                  id: canonicalJsonEncode(
                    jsonDecode(local.store['vocabulary_v2:$id'] as String)
                        as Map<String, Object?>,
                  ),
              },
            },
          ),
        ),
      );
      expect(second.isOk, isTrue);
      expect(second.appliedCount, 0);
    });

    test('lỗi giữa chừng: rollback chỉ phần mình thêm, dữ liệu cũ nguyên vẹn', () async {
      final local = _MemoryTarget();
      _seedLocal(local, _sampleRawSections());
      final before = Map<String, Object?>.from(local.store);
      final envelope = _decodeOrFail(utf8.encode(
        LocalBackupBuilder().build(
          rawSections: <String, Map<String, String>>{
            'vocabulary_v2': <String, String>{
              'word-1': jsonEncode(<String, Object?>{'id': 'word-1', 'word': 'metta', 'meaning': 'NEW'}),
              'word-3': jsonEncode(<String, Object?>{'id': 'word-3', 'word': 'panna', 'meaning': 'wisdom'}),
              'word-4': jsonEncode(<String, Object?>{'id': 'word-4', 'word': 'sati', 'meaning': 'mindfulness'}),
            },
          },
          rawSettings: const <String, Object?>{},
        ).encode(),
      ));
      final ticket = _ticket(
        envelope,
        buildLocalBackupPreview(
          envelope: envelope,
          localSections: const <String, Map<String, String>>{},
        ),
      );
      local.failOnKey = 'vocabulary_v2:word-4';

      final service = LocalBackupService(
        restoreTarget: local,
        journalDirectory: tempDir,
      );
      final result = await service.applyConfirmation(ticket);
      expect(result.kind, LocalRestoreOutcomeKind.failed);
      expect(result.rollbackIncomplete, isFalse);
      expect(result.rolledBackCount, 1);
      expect(result.appliedCount, 0); // đã rollback toàn bộ phần vừa thêm
      expect(local.store, before);
      expect(
        (await service.recoverInterruptedRestore()).state,
        LocalRestoreJournalState.aborted,
      );
    });

    test('FAIL-BEFORE/PASS-AFTER 1: tác vụ khác thêm trùng nội dung + crash ⇒ KHÔNG xoá', () async {
      final local = _MemoryTarget();
      final journal = _FaultyJournalStore();
      final envelope = _decodeOrFail(utf8.encode(
        LocalBackupBuilder().build(
          rawSections: <String, Map<String, String>>{
            'vocabulary_v2': <String, String>{
              'word-1': jsonEncode(<String, Object?>{'id': 'word-1', 'word': 'metta', 'meaning': 'one'}),
              'word-2': jsonEncode(<String, Object?>{'id': 'word-2', 'word': 'karuna', 'meaning': 'two'}),
            },
          },
          rawSettings: const <String, Object?>{},
        ).encode(),
      ));
      final ticket = _ticket(
        envelope,
        buildLocalBackupPreview(
          envelope: envelope,
          localSections: const <String, Map<String, String>>{},
        ),
      );
      final first = LocalBackupService(
        restoreTarget: local,
        journalStore: journal,
      );
      // Mô phỏng race: sau khi lập planned, tác vụ khác thêm word-1 y hệt;
      // phiên này bỏ qua word-1, chỉ put word-2 rồi chết trước commit.
      final firstItem = ticket.items.firstWhere((i) => i.id == 'word-1');
      await local.putIfAbsent(
        firstItem.section, firstItem.id, firstItem.storedValue);
      final beforeCrash = Map<String, Object?>.from(local.store);
      local.failFlush = true;
      final crashed = await first.applyConfirmation(ticket);
      expect(crashed.kind, LocalRestoreOutcomeKind.failed);
      expect(local.store, beforeCrash); // word-1 của tác vụ khác KHÔNG bị xoá
      expect(await LocalRestoreJournal(journal).inspect(), LocalRestoreJournalState.aborted);

      // Giả lập crash thật: nhật ký còn `pending` (chưa kịp đánh dấu aborted).
      await journal.write(journal.contents!.replaceFirst('"aborted"', '"pending"'));
      final restarted = LocalBackupService(
        restoreTarget: local,
        journalStore: journal,
      );
      final recovery = await restarted.recoverInterruptedRestore();
      expect(recovery.canApplyNewRestore, isFalse);
      expect(recovery.state, LocalRestoreJournalState.pending);
      expect(local.store, beforeCrash); // fail-closed: KHÔNG tự xoá gì cả
      final blocked = await restarted.applyConfirmation(ticket);
      expect(blocked.kind, LocalRestoreOutcomeKind.blocked);
      expect(local.store, beforeCrash);
      expect(await restarted.acknowledgeInterruptedJournal(), isTrue);
      expect(local.store, beforeCrash);
      expect(
        (await restarted.recoverInterruptedRestore()).canApplyNewRestore,
        isTrue,
      );
    });

    test('FAIL-BEFORE/PASS-AFTER 2: xoá journal lỗi sau commit ⇒ restart không xoá bản ghi', () async {
      final local = _MemoryTarget();
      final journal = _FaultyJournalStore()..failDelete = true;
      final envelope = _decodeOrFail(utf8.encode(
        LocalBackupBuilder().build(
          rawSections: <String, Map<String, String>>{
            'vocabulary_v2': <String, String>{
              'word-3': jsonEncode(<String, Object?>{'id': 'word-3', 'word': 'panna', 'meaning': 'wisdom'}),
            },
          },
          rawSettings: const <String, Object?>{},
        ).encode(),
      ));
      final ticket = _ticket(
        envelope,
        buildLocalBackupPreview(
          envelope: envelope,
          localSections: const <String, Map<String, String>>{},
        ),
      );
      final first = LocalBackupService(
        restoreTarget: local,
        journalStore: journal,
      );
      final result = await first.applyConfirmation(ticket);
      expect(result.isOk, isTrue);
      expect(result.journalClearFailed, isTrue);
      final restored = Map<String, Object?>.from(local.store);
      expect(await LocalRestoreJournal(journal).inspect(), LocalRestoreJournalState.committed);

      // Restart: journal committed còn sót ⇒ KHÔNG rollback bản ghi vừa khôi phục.
      journal.failDelete = false;
      final restarted = LocalBackupService(
        restoreTarget: local,
        journalStore: journal,
      );
      final recovery = await restarted.recoverInterruptedRestore();
      expect(recovery.canApplyNewRestore, isTrue);
      expect(local.store, restored);
      expect(await LocalRestoreJournal(journal).inspect(), LocalRestoreJournalState.absent);
    });

    test('FAIL-BEFORE/PASS-AFTER 3: journal chỉ fingerprint, không rò nội dung/bí mật', () async {
      const secret = 'AIzaSyDUMMYSECRET0123456789';
      final journal = FileLocalRestoreJournalStore(tempDir);
      final env = _decodeOrFail(utf8.encode(
        LocalBackupBuilder().build(
          rawSections: <String, Map<String, String>>{
            'vocabulary_v2': <String, String>{
              'word-9': jsonEncode(<String, Object?>{
                'id': 'word-9',
                'word': 'UNIQUE_WORD_MARKER_XYZ',
                'meaning': 'UNIQUE_MEANING_MARKER_ABC',
              }),
            },
          },
          rawSettings: const <String, Object?>{'api_key': secret},
        ).encode(),
      ));
      // Bảo vệ lần 1: encoder loại bỏ khoá bí mật khỏi tệp sao lưu.
      expect(env.encode(), isNot(contains(secret)));
      final ticket = _ticket(
        env,
        buildLocalBackupPreview(
          envelope: env,
          localSections: const <String, Map<String, String>>{},
        ),
      );
      // Giả lập crash ngay sau khi ghi journal pending, trước khi put xong.
      await LocalRestoreJournal(journal).start(ticket.items);
      final raw = await File('${tempDir.path}/in4up_restore_journal.json')
          .readAsString();
      expect(raw, contains('"fingerprint"'));
      expect(raw, contains('"pending"'));
      expect(raw, isNot(contains('UNIQUE_WORD_MARKER_XYZ')));
      expect(raw, isNot(contains('UNIQUE_MEANING_MARKER_ABC')));
      expect(raw, isNot(contains(secret)));
      expect(raw, isNot(contains('canonicalJson')));
      final restarted = LocalBackupService(
        restoreTarget: _MemoryTarget(),
        journalStore: journal,
      );
      expect(
        (await restarted.recoverInterruptedRestore()).canApplyNewRestore,
        isFalse,
      );
    });

    test('FAIL-BEFORE/PASS-AFTER 4: lỗi đọc/ghi journal ⇒ fail closed, không báo thành công giả', () async {
      final local = _MemoryTarget();
      final readFail = _FaultyJournalStore()..failRead = true;
      final s1 = LocalBackupService(restoreTarget: local, journalStore: readFail);
      final recovery = await s1.recoverInterruptedRestore();
      expect(recovery.state, LocalRestoreJournalState.ioError);
      expect(recovery.canApplyNewRestore, isFalse);
      final b1 = await s1.applyConfirmation(
        LocalRestoreConfirmation(
          items: [], skippedConflicts: 0, skippedIdentical: 0,
          createdAt: DateTime.utc(2026),
        ),
      );
      expect(b1.kind, LocalRestoreOutcomeKind.blocked);
      expect(b1.isOk, isFalse);

      final writeFail = _FaultyJournalStore()..failWrite = true;
      final env = _decodeOrFail(utf8.encode(
        LocalBackupBuilder().build(
          rawSections: <String, Map<String, String>>{
            'vocabulary_v2': <String, String>{
              'word-8': jsonEncode(<String, Object?>{'id': 'word-8', 'word': 'sati'}),
            },
          },
          rawSettings: const <String, Object?>{},
        ).encode(),
      ));
      final ticket = _ticket(
        env,
        buildLocalBackupPreview(
          envelope: env,
          localSections: const <String, Map<String, String>>{},
        ),
      );
      final s2 = LocalBackupService(restoreTarget: local, journalStore: writeFail);
      final r2 = await s2.applyConfirmation(ticket);
      expect(r2.kind, LocalRestoreOutcomeKind.failed);
      expect(r2.isOk, isFalse);
      expect(local.store.isEmpty, isTrue); // không ghi Hive khi chưa có nhật ký
    });

    test('FAIL-BEFORE/PASS-AFTER 5: bên ngoài đổi bản ghi khi rollback ⇒ fail closed, không xoá', () async {
      final local = _MemoryTarget();
      final service = LocalBackupService(
        restoreTarget: local,
        journalStore: _FaultyJournalStore(),
      );
      final env = _decodeOrFail(utf8.encode(
        LocalBackupBuilder().build(
          rawSections: <String, Map<String, String>>{
            'vocabulary_v2': <String, String>{
              'word-1': jsonEncode(<String, Object?>{'id': 'word-1', 'word': 'metta', 'meaning': 'one'}),
              'word-2': jsonEncode(<String, Object?>{'id': 'word-2', 'word': 'karuna', 'meaning': 'two'}),
              'word-3': jsonEncode(<String, Object?>{'id': 'word-3', 'word': 'panna', 'meaning': 'three'}),
            },
          },
          rawSettings: const <String, Object?>{},
        ).encode(),
      ));
      final ticket = _ticket(
        env,
        buildLocalBackupPreview(
          envelope: env,
          localSections: const <String, Map<String, String>>{},
        ),
      );
      local.failOnKey = 'vocabulary_v2:word-3';
      // Sau khi phiên này put word-1, tác vụ khác ghi đè word-1.
      final wrapped = _MemoryTargetWithHook(
        inner: local,
        afterPut: (section, id) async {
          if (id == 'word-1') {
            local.store['vocabulary_v2:word-1'] =
                '{"id":"word-1","word":"EXTERNAL_EDIT"}';
          }
        },
      );
      final result = await service.applyConfirmation(
        ticket,
        target: wrapped,
      );
      expect(result.kind, LocalRestoreOutcomeKind.failed);
      expect(result.rollbackIncomplete, isTrue);
      expect(local.store['vocabulary_v2:word-1'], contains('EXTERNAL_EDIT'));
      expect(
        (await service.recoverInterruptedRestore()).canApplyNewRestore,
        isFalse,
      );
    });

    test('FAIL-BEFORE/PASS-AFTER 6: xen kẽ đúng khoảng contains→put ⇒ KHÔNG ghi đè bản ghi tác vụ khác', () async {
      final local = _MemoryTarget();
      final service = LocalBackupService(
        restoreTarget: local,
        journalStore: _FaultyJournalStore(),
      );
      final env = _decodeOrFail(utf8.encode(
        LocalBackupBuilder().build(
          rawSections: <String, Map<String, String>>{
            'vocabulary_v2': <String, String>{
              'word-1': jsonEncode(<String, Object?>{
                'id': 'word-1',
                'word': 'metta',
                'meaning': 'one',
              }),
            },
          },
          rawSettings: const <String, Object?>{},
        ).encode(),
      ));
      final ticket = _ticket(
        env,
        buildLocalBackupPreview(
          envelope: env,
          localSections: const <String, Map<String, String>>{},
        ),
      );
      const competitor = '{"id":"word-1","word":"COMPETITOR"}';
      final wrapped = _MemoryTargetWithHook(
        inner: local,
        // Tác vụ khác chen đúng trước bước kiểm tra điều kiện của lượt thêm.
        beforePutIfAbsent: (section, id) async {
          if (id == 'word-1') {
            await local.putIfAbsent(section, id, competitor);
          }
        },
      );
      final result = await service.applyConfirmation(ticket, target: wrapped);
      expect(result.kind, LocalRestoreOutcomeKind.applied);
      expect(result.appliedCount, 0);
      expect(result.skippedCount, greaterThanOrEqualTo(1));
      expect(result.rollbackIncomplete, isFalse);
      expect(local.store['vocabulary_v2:word-1'], competitor);
      expect(
        (await service.recoverInterruptedRestore()).canApplyNewRestore,
        isTrue,
      );
    });

    test('FAIL-BEFORE/PASS-AFTER 7: xen kẽ đúng khoảng read→delete khi rollback ⇒ KHÔNG xoá dữ liệu bên ngoài', () async {
      final local = _MemoryTarget();
      final service = LocalBackupService(
        restoreTarget: local,
        journalStore: _FaultyJournalStore(),
      );
      final env = _decodeOrFail(utf8.encode(
        LocalBackupBuilder().build(
          rawSections: <String, Map<String, String>>{
            'vocabulary_v2': <String, String>{
              'word-1': jsonEncode(<String, Object?>{
                'id': 'word-1',
                'word': 'metta',
                'meaning': 'one',
              }),
              'word-2': jsonEncode(<String, Object?>{
                'id': 'word-2',
                'word': 'karuna',
                'meaning': 'two',
              }),
            },
          },
          rawSettings: const <String, Object?>{},
        ).encode(),
      ));
      final ticket = _ticket(
        env,
        buildLocalBackupPreview(
          envelope: env,
          localSections: const <String, Map<String, String>>{},
        ),
      );
      local.failOnKey = 'vocabulary_v2:word-2';
      const external = '{"id":"word-1","word":"COMPETITOR_EDIT"}';
      final wrapped = _MemoryTargetWithHook(
        inner: local,
        // Bên ngoài đổi nội dung đúng trước bước kiểm tra điều kiện của rollback.
        beforeDeleteIfMatches: (section, id) async {
          if (id == 'word-1') local.store['vocabulary_v2:word-1'] = external;
        },
      );
      final result = await service.applyConfirmation(ticket, target: wrapped);
      expect(result.kind, LocalRestoreOutcomeKind.failed);
      expect(result.rollbackIncomplete, isTrue);
      expect(local.store['vocabulary_v2:word-1'], external);
      expect(local.store.containsKey('vocabulary_v2:word-2'), isFalse);
      expect(
        (await service.recoverInterruptedRestore()).canApplyNewRestore,
        isFalse,
      );
    });
  });
}

/// Bọc [_MemoryTarget] để chèn hành vi của tác vụ khác đúng các khoảng race
/// (trước khi kiểm tra điều kiện, hoặc ngay sau khi thêm thành công).
class _MemoryTargetWithHook implements LocalBackupTarget {
  _MemoryTargetWithHook({
    required this.inner,
    this.afterPut,
    this.beforePutIfAbsent,
    this.beforeDeleteIfMatches,
  });

  final _MemoryTarget inner;
  final Future<void> Function(String section, String id)? afterPut;
  final Future<void> Function(String section, String id)? beforePutIfAbsent;
  final Future<void> Function(String section, String id)?
      beforeDeleteIfMatches;

  @override
  Future<bool> contains(String section, String id) =>
      inner.contains(section, id);

  @override
  Future<Object?> read(String section, String id) => inner.read(section, id);

  @override
  Future<bool> putIfAbsent(String section, String id, Object? value) async {
    if (beforePutIfAbsent != null) {
      await beforePutIfAbsent!(section, id);
    }
    final inserted = await inner.putIfAbsent(section, id, value);
    if (inserted && afterPut != null) await afterPut!(section, id);
    return inserted;
  }

  @override
  Future<bool> deleteIfMatches(
    String section,
    String id,
    String expectedFingerprint,
  ) async {
    if (beforeDeleteIfMatches != null) {
      await beforeDeleteIfMatches!(section, id);
    }
    return inner.deleteIfMatches(section, id, expectedFingerprint);
  }

  @override
  Future<void> flush() => inner.flush();
}

/// Điều phối cổng khoá: HUB rà `f402f915` chỉ ra `_inFlight` đơn lẻ mất dấu
/// lượt A chậm khi lượt B nhanh hoàn tất trước ⇒ restore chạy khi A còn ghi.
void _writeGateTests() {
  group('BACKUP-LOCAL-SAFE-001 — điều phối LocalBackupWriteGate', () {
    test('FAIL-BEFORE/PASS-AFTER 8: A chậm/B nhanh ⇒ runRestore phải đợi TOÀN BỘ lượt trước', () async {
      final gate = LocalBackupWriteGate.instance;
      final events = <String>[];
      final releaseA = Completer<void>();

      final slow = gate.run(() async {
        events.add('A:start');
        await releaseA.future;
        events.add('A:end');
      });
      final fast = gate.run(() async {
        events.add('B:start');
        events.add('B:end');
      });
      await fast;
      expect(events, <String>['A:start', 'B:start', 'B:end']);

      final restore = gate.runRestore(() async {
        events.add('R:start');
        events.add('R:end');
      });
      for (var i = 0; i < 5; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      expect(events, isNot(contains('R:start')),
          reason: 'Restore chạy trong khi lượt A chậm còn đang ghi');
      releaseA.complete();
      await Future.wait(<Future<void>>[slow, restore]);
      expect(events.indexOf('A:end'), lessThan(events.indexOf('R:start')));
      expect(events.last, 'R:end');
    });

    test('FAIL-BEFORE/PASS-AFTER 9: lỗi không kẹt cổng, restore liên tiếp và ghi thường chờ restore', () async {
      final gate = LocalBackupWriteGate.instance;
      final events = <String>[];
      final releaseR1 = Completer<void>();

      await expectLater(
        gate.run(() async {
          events.add('bad:start');
          throw StateError('write failed');
        }),
        throwsA(isA<StateError>()),
      );
      await gate.run(() async {
        events.add('ok-after-error');
      });
      expect(events, contains('ok-after-error'));

      final r1 = gate.runRestore(() async {
        events.add('R1:start');
        await releaseR1.future;
        events.add('R1:end');
        throw StateError('restore failed');
      });
      final ordinary = gate.run(() async {
        events.add('C:end');
      });
      final r2 = gate.runRestore(() async {
        events.add('R2:end');
      });
      for (var i = 0; i < 5; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      expect(events, isNot(contains('C:end')));
      expect(events, isNot(contains('R2:end')));

      releaseR1.complete();
      await expectLater(r1, throwsA(isA<StateError>()));
      await Future.wait(<Future<void>>[ordinary, r2]);
      expect(events.indexOf('R1:end'), lessThan(events.indexOf('C:end')));
      expect(events.indexOf('R1:end'), lessThan(events.indexOf('R2:end')));
    });
  });
}
