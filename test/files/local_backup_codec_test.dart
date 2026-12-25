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

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:in4up/features/backup/services/local_backup_restore.dart';
import 'package:in4up/features/backup/services/local_backup_schema.dart';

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
      expect(encoded, isNot(contains('api_key')));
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
      expect(plan.canApply, isFalse);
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

    test('bất biến nguồn: không mạng, không ghi/xoá Hive khi xem trước', () {
      final service = _read(_kSourceService);
      expect(service, isNot(contains('HttpClient')));
      expect(service, isNot(contains("package:http/")));
      expect(service, isNot(contains('Firebase')));
      expect(service, isNot(contains('.put(')));
      expect(service, isNot(contains('.delete(')));
      expect(service, isNot(contains('.clear(')));

      final schema = _read(_kSourceSchema);
      expect(schema, isNot(contains('dart:io')));
      expect(schema, isNot(contains('package:flutter/')));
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
}

/// Bộ nhớ giả cho khôi phục: không đụng Hive thật, mô phỏng được gián đoạn
/// và khởi động lại giữa chừng.
class _MemoryTarget implements LocalBackupTarget {
  final Map<String, Object?> store = <String, Object?>{};
  String? failOnKey;
  int flushCount = 0;

  String _key(String section, String id) => '$section:$id';

  @override
  Future<bool> contains(String section, String id) async =>
      store.containsKey(_key(section, id));

  @override
  Future<Object?> read(String section, String id) async =>
      store[_key(section, id)];

  @override
  Future<void> put(String section, String id, Object? value) async {
    final key = _key(section, id);
    if (key == failOnKey) throw const FileSystemException('simulated failure');
    store[key] = value;
  }

  @override
  Future<void> delete(String section, String id) async {
    store.remove(_key(section, id));
  }

  @override
  Future<void> flush() async {
    flushCount++;
  }
}

void _seedLocal(_MemoryTarget target, Map<String, Map<String, String>> sections) {
  sections.forEach((section, records) {
    records.forEach((id, raw) {
      final decoded = jsonDecode(raw) as Map<String, Object?>;
      target.store['$section:$id'] = section == 'vocabulary_meta'
          ? jsonEncode(decoded['values'])
          : section == 'safe_settings'
              ? decoded['value']
              : raw;
    });
  });
}

void _restoreTests() {
  group('BACKUP-LOCAL-SAFE-001 — khôi phục chỉ thêm mới + rollback', () {
    late Directory tempDir;

    setUp(() => tempDir = Directory.systemTemp.createTempSync('in4up_backup_'));
    tearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    LocalBackupEnvelope _exportFrom(
      Map<String, Map<String, String>> sections,
      Map<String, Object?> settings,
    ) =>
        LocalBackupBuilder(now: DateTime.utc(2026, 12, 25)).build(
          rawSections: sections,
          rawSettings: settings,
        );

    LocalBackupEnvelope _decodeOrFail(List<int> bytes) {
      final decoded = decodeLocalBackup(Uint8List.fromList(bytes));
      expect(decoded.isOk, isTrue, reason: '${decoded.failure}');
      return decoded.envelope!;
    }

    test('round-trip production: xuất → giải mã → preview → áp dụng → idempotent', () async {
      final local = _MemoryTarget();
      _seedLocal(local, _sampleRawSections(meaning: 'old meaning'));
      local.store['settings:font_size'] = 16.0;

      final exported = _exportFrom(
        <String, Map<String, String>>{
          ..._sampleRawSections(meaning: 'edited meaning'),
          'vocabulary_v2': <String, String>{
            ..._sampleRawSections(meaning: 'edited meaning')['vocabulary_v2']!,
            'word-3': jsonEncode(<String, Object?>{
              'id': 'word-3', 'word': 'panna', 'meaning': 'wisdom',
            }),
          },
        },
        const <String, Object?>{'font_size': 18.0, 'reader_line_height': 1.6, 'api_key': 'MUST_NOT_APPEAR'},
      );
      final bytes = utf8.encode(exported.encode());
      expect(utf8.decode(bytes), isNot(contains('MUST_NOT_APPEAR')));

      final envelope = _decodeOrFail(bytes);
      final preview = buildLocalBackupPreview(
        envelope: envelope,
        localSections: <String, Map<String, String>>{
          'vocabulary_v2': <String, String>{
            'word-1': canonicalJsonEncode(jsonDecode(local.store['vocabulary_v2:word-1'] as String) as Map<String, Object?>),
            'word-2': canonicalJsonEncode(jsonDecode(local.store['vocabulary_v2:word-2'] as String) as Map<String, Object?>),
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
      expect(preview.conflicts.length, 2); // word-1 & font_size bị sửa
      expect(preview.identicalIds, contains('vocabulary_v2:word-2'));

      final plan = buildConservativeMergePlan(
        envelope: envelope,
        localSections: <String, Map<String, String>>{
          'vocabulary_v2': <String, String>{
            'word-1': canonicalJsonEncode(jsonDecode(local.store['vocabulary_v2:word-1'] as String) as Map<String, Object?>),
            'word-2': canonicalJsonEncode(jsonDecode(local.store['vocabulary_v2:word-2'] as String) as Map<String, Object?>),
          },
        },
      );
      expect(plan.canApply, isTrue);
      expect(plan.deletions, 0);
      expect(plan.overwrites, 0);

      final service = LocalBackupService(
        restoreTarget: local,
        journalDirectory: tempDir,
      );
      final ticket = buildRestoreConfirmation(envelope: envelope, preview: preview);
      final result = await service.applyConfirmation(ticket);
      expect(result.kind, LocalRestoreOutcomeKind.applied);
      expect(result.appliedCount, ticket.items.length);
      // Dữ liệu cũ nguyên vẹn
      expect(local.store['vocabulary_v2:word-1'],
          contains('old meaning'));
      expect(local.store['settings:font_size'], 16.0); // không ghi đè
      expect(local.store['settings:reader_line_height'], 1.6);
      expect(local.store.containsKey('settings:api_key'), isFalse);
      expect(File('${tempDir.path}/in4up_restore_journal.json').existsSync(), isFalse);

      // Áp dụng lại lần 2 ⇒ không ghi đè, không thêm trùng
      final second = await service.applyConfirmation(buildRestoreConfirmation(
        envelope: envelope,
        preview: buildLocalBackupPreview(
          envelope: envelope,
          localSections: <String, Map<String, String>>{
            'vocabulary_v2': <String, String>{
              'word-1': canonicalJsonEncode(jsonDecode(local.store['vocabulary_v2:word-1'] as String) as Map<String, Object?>),
              'word-2': canonicalJsonEncode(jsonDecode(local.store['vocabulary_v2:word-2'] as String) as Map<String, Object?>),
              'word-3': canonicalJsonEncode(jsonDecode(local.store['vocabulary_v2:word-3'] as String) as Map<String, Object?>),
            },
            'safe_settings': <String, String>{
              'font_size': canonicalJsonEncode(<String, Object?>{'key': 'font_size', 'value': 16.0}),
              'reader_line_height': canonicalJsonEncode(<String, Object?>{'key': 'reader_line_height', 'value': 1.6}),
            },
          },
        ),
      ));
      expect(second.appliedCount, 0);
    });

    test('lỗi giữa chừng: rollback toàn bộ phần vừa ghi, dữ liệu cũ nguyên vẹn', () async {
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
      final preview = buildLocalBackupPreview(
        envelope: envelope,
        localSections: <String, Map<String, String>>{},
      );
      final ticket = buildRestoreConfirmation(envelope: envelope, preview: preview);
      local.failOnKey = 'vocabulary_v2:word-4';

      final service = LocalBackupService(
        restoreTarget: local,
        journalDirectory: tempDir,
      );
      final result = await service.applyConfirmation(ticket);
      expect(result.kind, LocalRestoreOutcomeKind.failed);
      expect(result.rolledBackCount, result.appliedCount);
      expect(local.store, before);
      expect(File('${tempDir.path}/in4up_restore_journal.json').existsSync(), isFalse);
    });

    test('gián đoạn/restart: nhật ký chỉ xoá đúng nội dung mình đã thêm', () async {
      final local = _MemoryTarget();
      _seedLocal(local, _sampleRawSections());
      final before = Map<String, Object?>.from(local.store);
      final envelope = _decodeOrFail(utf8.encode(
        LocalBackupBuilder().build(
          rawSections: <String, Map<String, String>>{
            'vocabulary_v2': <String, String>{
              ..._sampleRawSections()['vocabulary_v2']!,
              'word-3': jsonEncode(<String, Object?>{'id': 'word-3', 'word': 'panna', 'meaning': 'wisdom'}),
            },
          },
          rawSettings: const <String, Object?>{},
        ).encode(),
      ));
      final ticket = buildRestoreConfirmation(
        envelope: envelope,
        preview: buildLocalBackupPreview(
          envelope: envelope,
          localSections: <String, Map<String, String>>{},
        ),
      );

      // Phiên trước ghi nhật ký rồi chết sau khi thêm item đầu tiên.
      await LocalRestoreJournal(tempDir).write(ticket.items);
      await local.put(ticket.items.first.section, ticket.items.first.id,
          ticket.items.first.storedValue);

      final service = LocalBackupService(
        restoreTarget: local,
        journalDirectory: tempDir,
      );
      final recovered = await service.recoverInterruptedRestore();
      expect(recovered, 1);
      expect(local.store, before);

      // Trường hợp người dùng đã sửa khoá đó sau gián đoạn ⇒ GIỮ NGUYÊN.
      await LocalRestoreJournal(tempDir).write(ticket.items);
      await local.put(ticket.items.first.section, ticket.items.first.id,
          '{"id":"word-3","word":"panna","meaning":"user edited"}');
      final recovered2 = await service.recoverInterruptedRestore();
      expect(recovered2, 0);
      expect(local.store['vocabulary_v2:word-3'],
          contains('user edited'));
    });
  });
}
