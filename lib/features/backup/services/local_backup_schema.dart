// lib/features/backup/services/local_backup_schema.dart
//
// BACKUP-LOCAL-SAFE-001 · THƯ-33 — Lõi thuần của sao lưu cục bộ an toàn.
//
// File này CỐ Ý không import `dart:io`, `package:flutter/*` hay bất kỳ plugin
// nào: mọi quy tắc mã hoá, kiểm tra an toàn, phát hiện trùng/xung đột và lập
// kế hoạch gộp đều chạy được trong unit test VM thuần (<1 giây).
//
// Bất biến (THƯ-33):
//   - Chỉ đóng gói các phần được phép; KHÔNG đóng gói khoá API, token, đăng nhập.
//   - Mọi tệp vào đều được kiểm kích thước, phiên bản, cấu trúc và dấu vân tay
//     trước khi hiển thị tóm tắt cho người dùng.
//   - Kế hoạch gộp CHỈ là bản xem trước: không tự xoá, không tự ghi đè, không
//     tự quyết bản thắng; nút ghi khôi phục CHƯA được nối.

library;

import 'dart:convert';
import 'dart:typed_data';

/// Định danh định dạng tệp sao lưu cục bộ (không phải tệp đồng bộ đám mây).
const String kLocalBackupFormat = 'in4up.local-backup';

/// Phiên bản lược đồ. Tăng khi đổi cấu trúc; phiên bản lạ bị TỪ CHỐI.
const int kLocalBackupVersion = 1;

/// Trần kích thước tệp (8 MiB) — chặn đọc/parse tệp khổng lồ gây OOM.
const int kMaxLocalBackupBytes = 8 * 1024 * 1024;

/// Trần số bản ghi trên mỗi tệp.
const int kMaxLocalBackupRecords = 50000;

/// Trần kích thước JSON của MỘT bản ghi (64 KiB) sau khi chuẩn hoá.
const int kMaxLocalBackupRecordBytes = 64 * 1024;

/// Trần độ dài khoá/id của bản ghi.
const int kMaxLocalBackupIdLength = 256;

/// Các phần dữ liệu được phép xuất theo THƯ-33.
///
/// Mỗi phần ứng với một kho Hive có thật trong production; phần không nằm ở
/// đây (PDF, âm thanh, ảnh, model, từ điển, xác thực) KHÔNG được sao lưu.
enum LocalBackupSection {
  /// `vocabulary_v2` — `WordEntry.toJson()`: từ/cụm, nghĩa, tags ngôn ngữ &
  /// chủ đề, 3 chiều SM-2 (lịch sử ôn), conceptId, anchor nguồn.
  vocabularyV2('vocabulary_v2'),

  /// `vocabulary_meta` — danh sách ngôn ngữ/chủ đề tuỳ chỉnh.
  vocabularyMeta('vocabulary_meta'),

  /// `concept_nodes_v1` — nút khái niệm đa ngữ liên kết với từ vựng.
  conceptNodesV1('concept_nodes_v1'),

  /// `saved_words` — kho từ đã lưu dạng legacy (`StorageService`).
  savedWords('saved_words'),

  /// `settings` — CHỈ các khoá cài đặt giao diện/học nằm trong [kSafeSettingKeys].
  safeSettings('safe_settings');

  const LocalBackupSection(this.id);

  final String id;

  static LocalBackupSection? fromId(String id) {
    for (final section in values) {
      if (section.id == id) return section;
    }
    return null;
  }
}

/// Danh sách TRẮNG khoá cài đặt được phép sao lưu.
///
/// Mọi khoá không có trong danh sách này bị bỏ qua — kể cả khi nó không khớp
/// mẫu khoá bí mật. Đây là lớp phòng vệ đầu tiên chống rò API key / token /
/// thông tin đăng nhập / đường dẫn tệp cá nhân.
const Set<String> kSafeSettingKeys = <String>{
  'font_size',
  'reader_line_height',
  'read_font_family_v1',
  'read_background_v1',
  'read_text_align',
  'read_chrome_layout_v1',
  'read_focus_title_position',
  'ipa_color_visibility',
  'ipa_color_by_type',
  'ipa_display_mode',
  'ipa_fade_known',
  'ipa_legend_visible',
  'show_translation',
  'translation_target_language',
  'tts_speed',
  'last_playback_speed',
  'shadowing_playback_speed',
  'shadowing_repeat_count',
  'shell_compact_mode',
  'shell_auto_hide_mode_switch',
  'shell_long_press_mode_switch',
  'shell_remember_last_sub_mode',
  'shell_content_order_v1',
  'default_read_content_source_v1',
  'default_listen_content_source_v1',
  'default_understand_workspace_mode_v1',
  'garden_onboarding_seen_v1',
  'sentence_structure_settings_v1',
  'background_darkness',
  'color_mode',
};

/// Mẫu khoá KHÔNG BAO GIỜ được phép xuất sang tệp sao lưu.
///
/// Áp dụng cho cả khoá cài đặt lẫn khoá bên trong từng bản ghi; không áp dụng
/// cho *giá trị* từ vựng (vì "token", "key" có thể là từ cần học).
final RegExp kSecretKeyPattern = RegExp(
  r'(api[-_ ]?key|token|secret|password|passwd|credential|auth|'
  r'refresh|private[-_ ]?key|bearer|cookie|session[-_ ]?id|client[-_ ]?secret)',
  caseSensitive: false,
);

/// Mẫu giá trị trông như khoá/token thật — dùng riêng cho cài đặt & metadata.
final RegExp kSecretValuePattern = RegExp(
  r'(Bearer\s+[A-Za-z0-9._~+/=-]{12,}|AIza[0-9A-Za-z_-]{20,}|'
  r'sk-[A-Za-z0-9_-]{16,}|ghp_[A-Za-z0-9]{20,})',
);

/// Mã lỗi có cấu trúc khi đọc/kiểm tệp sao lưu (không chứa dữ liệu người dùng).
enum LocalBackupFailureCode {
  tooLarge,
  invalidUtf8,
  invalidJson,
  malformedEnvelope,
  unsupportedFormat,
  unsupportedVersion,
  unknownSection,
  tooManyRecords,
  recordTooLarge,
  fingerprintMismatch,
  secretDetected,
  ioCancelled,
  ioPermissionDenied,
  ioNoSpace,
  ioWriteFailed,
}

class LocalBackupFailure {
  const LocalBackupFailure(this.code, this.message);

  final LocalBackupFailureCode code;
  final String message;

  @override
  String toString() => 'LocalBackupFailure(${code.name}: $message)';
}

/// Một bản ghi đã chuẩn hoá, kèm dấu vân tay để so sánh trùng/xung đột.
class LocalBackupRecord {
  const LocalBackupRecord({
    required this.id,
    required this.data,
    required this.fingerprint,
  });

  final String id;
  final Map<String, Object?> data;

  /// Dấu vân tay xác định của [data]: `<byteLength>:<fnv1a32>`.
  /// Khi so sánh hai bản ghi cùng id, so sánh thêm [canonicalJson] để loại
  /// trừ hoàn toàn khả năng va chạm hash.
  final String fingerprint;

  String get canonicalJson => canonicalJsonEncode(data);
}

/// Tệp sao lưu đã giải mã & kiểm tra toàn vẹn.
class LocalBackupEnvelope {
  const LocalBackupEnvelope({
    required this.version,
    required this.createdAt,
    required this.sections,
    this.skippedRecords = 0,
  });

  final int version;
  final DateTime createdAt;

  /// `section.id` → danh sách bản ghi.
  final Map<String, List<LocalBackupRecord>> sections;
  final int skippedRecords;

  int get totalRecords =>
      sections.values.fold<int>(0, (sum, list) => sum + list.length);

  Map<String, Object?> toJson() => <String, Object?>{
        'format': kLocalBackupFormat,
        'version': version,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'skippedRecords': skippedRecords,
        'sections': <String, Object?>{
          for (final entry in sections.entries)
            entry.key: <Object?>[
              for (final record in entry.value)
                <String, Object?>{
                  'id': record.id,
                  'fingerprint': record.fingerprint,
                  'data': record.data,
                },
            ],
        },
      };

  String encode() => const JsonEncoder.withIndent('  ').convert(toJson());
}

class LocalBackupDecodeResult {
  const LocalBackupDecodeResult.ok(this.envelope) : failure = null;
  const LocalBackupDecodeResult.fail(this.failure) : envelope = null;

  final LocalBackupEnvelope? envelope;
  final LocalBackupFailure? failure;

  bool get isOk => envelope != null;
}

/// Một id vừa tồn tại trên máy vừa có trong tệp, nhưng NỘI DUNG KHÁC NHAU.
class LocalBackupConflict {
  const LocalBackupConflict({
    required this.section,
    required this.id,
    required this.localFingerprint,
    required this.incomingFingerprint,
  });

  final String section;
  final String id;
  final String localFingerprint;
  final String incomingFingerprint;
}

/// Báo cáo xem trước trước khi người dùng xác nhận (KHÔNG ghi gì vào máy).
class LocalBackupPreview {
  const LocalBackupPreview({
    required this.counts,
    required this.newIds,
    required this.identicalIds,
    required this.conflicts,
    required this.skippedRecords,
    required this.restoreWriteEnabled,
  });

  final Map<String, int> counts;
  final List<String> newIds;
  final List<String> identicalIds;
  final List<LocalBackupConflict> conflicts;
  final int skippedRecords;

  /// Luôn `false` ở bước xem trước (read-only). Ghi chỉ mở sau khi người dùng
  /// xác nhận và tạo vé `LocalRestoreConfirmation` (xem local_backup_restore.dart).
  final bool restoreWriteEnabled;

  int get totalRecords =>
      counts.values.fold<int>(0, (sum, count) => sum + count);
}

/// Kế hoạch gộp bảo thủ: chỉ liệt kê id MỚI, không xoá, không ghi đè.
class LocalBackupMergePlan {
  const LocalBackupMergePlan({
    required this.additiveOnly,
    required this.conflicts,
  });

  /// Bản ghi có id chưa từng tồn tại trên máy — ứng viên thêm mới duy nhất.
  final List<LocalBackupRecord> additiveOnly;
  final List<LocalBackupConflict> conflicts;

  int get deletions => 0;
  int get overwrites => 0;

  /// Chỉ áp dụng được khi không có xoá/ghi đè; việc ghi thực sự do
  /// `LocalBackupService.applyConfirmation` thực hiện với nhật ký rollback.
  bool get canApply => deletions == 0 && overwrites == 0;
}

/// Băm FNV-1a 32-bit (web-safe, không phụ thuộc int 64-bit) dùng kèm độ dài
/// byte để phát hiện khác biệt nội dung. So sánh cuối cùng luôn dùng chuỗi
/// JSON chuẩn hoá, nên không có rủi ro giả nhầm do va chạm băm.
int fnv1a32(List<int> bytes) {
  var hash = 0x811c9dc5;
  for (final byte in bytes) {
    hash ^= byte;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  return hash;
}

/// Mã hoá JSON tất định (khoá sắp xếp đệ quy) để so sánh nội dung công bằng.
String canonicalJsonEncode(Object? value) {
  Object? normalize(Object? input) {
    if (input is Map) {
      final keys = input.keys.map((k) => k.toString()).toList()..sort();
      return <String, Object?>{
        for (final key in keys) key: normalize(input[key]),
      };
    }
    if (input is List) return [for (final item in input) normalize(item)];
    return input;
  }

  return jsonEncode(normalize(value));
}

String fingerprintOf(Map<String, Object?> data) {
  final canonical = canonicalJsonEncode(data);
  final bytes = utf8.encode(canonical);
  return '${bytes.length}:${fnv1a32(bytes).toRadixString(16).padLeft(8, '0')}';
}

/// Kiểm tra mọi khoá (đệ quy) trong một bản ghi — chặn rò khoá bí mật.
bool containsSecretKey(Object? value, [int depth = 0]) {
  if (depth > 8) return false;
  if (value is Map) {
    for (final entry in value.entries) {
      final key = entry.key.toString();
      if (kSecretKeyPattern.hasMatch(key)) return true;
      if (containsSecretKey(entry.value, depth + 1)) return true;
    }
    return false;
  }
  if (value is List) {
    for (final item in value) {
      if (containsSecretKey(item, depth + 1)) return true;
    }
  }
  return false;
}

/// Kiểm tra giá trị cài đặt có trông như khoá/token thật hay không.
String? findSecretValue(Object? value, [int depth = 0]) {
  if (depth > 6) return null;
  if (value is String) {
    return kSecretValuePattern.hasMatch(value) ? 'value' : null;
  }
  if (value is Map) {
    for (final entry in value.entries) {
      if (findSecretValue(entry.value, depth + 1) != null) {
        return entry.key.toString();
      }
    }
  } else if (value is List) {
    for (final item in value) {
      if (findSecretValue(item, depth + 1) != null) return 'item';
    }
  }
  return null;
}

/// Xây dựng tệp sao lưu từ ảnh chụp kho Hive thô (mỗi phần: `id → rawJson`).
///
/// Không đọc Hive trực tiếp — production I/O cung cấp ảnh chụp đã lọc để lõi
/// này vẫn thuần và kiểm thử được với dữ liệu mẫu vô hại.
class LocalBackupBuilder {
  LocalBackupBuilder({DateTime? now}) : _now = now ?? DateTime.now();

  final DateTime _now;
  int _skippedRecords = 0;

  int get skippedRecords => _skippedRecords;

  LocalBackupEnvelope build({
    required Map<String, Map<String, String>> rawSections,
    required Map<String, Object?> rawSettings,
  }) {
    _skippedRecords = 0;
    final sections = <String, List<LocalBackupRecord>>{};

    for (final section in LocalBackupSection.values) {
      if (section == LocalBackupSection.safeSettings) continue;
      final raw = rawSections[section.id];
      if (raw == null) continue;
      final records = <LocalBackupRecord>[];
      final seenIds = <String>{};

      raw.forEach((id, rawJson) {
        if (id.isEmpty || id.length > kMaxLocalBackupIdLength ||
            seenIds.contains(id)) {
          _skippedRecords++;
          return;
        }
        if (kSecretKeyPattern.hasMatch(id)) {
          _skippedRecords++;
          return;
        }
        Object? decoded;
        try {
          decoded = jsonDecode(rawJson);
        } catch (_) {
          _skippedRecords++;
          return;
        }
        if (decoded is! Map) {
          _skippedRecords++;
          return;
        }
        final data = decoded.map(
          (key, value) => MapEntry(key.toString(), value),
        );
        if (containsSecretKey(data)) {
          _skippedRecords++;
          return;
        }
        final record = LocalBackupRecord(
          id: id,
          data: data,
          fingerprint: fingerprintOf(data),
        );
        if (utf8.encode(record.canonicalJson).length >
            kMaxLocalBackupRecordBytes) {
          _skippedRecords++;
          return;
        }
        seenIds.add(id);
        records.add(record);
      });

      if (records.isNotEmpty) sections[section.id] = records;
    }

    final safeSettings = <LocalBackupRecord>[];
    rawSettings.forEach((key, value) {
      if (!kSafeSettingKeys.contains(key)) return;
      if (kSecretKeyPattern.hasMatch(key) ||
          findSecretValue(value) != null) {
        _skippedRecords++;
        return;
      }
      final data = <String, Object?>{'key': key, 'value': value};
      final record = LocalBackupRecord(
        id: key,
        data: data,
        fingerprint: fingerprintOf(data),
      );
      if (utf8.encode(record.canonicalJson).length >
          kMaxLocalBackupRecordBytes) {
        _skippedRecords++;
        return;
      }
      safeSettings.add(record);
    });
    if (safeSettings.isNotEmpty) {
      sections[LocalBackupSection.safeSettings.id] = safeSettings;
    }

    return LocalBackupEnvelope(
      version: kLocalBackupVersion,
      createdAt: _now.toUtc(),
      sections: sections,
      skippedRecords: _skippedRecords,
    );
  }
}

/// Giải mã + kiểm tra an toàn toàn bộ tệp trước khi trả về UI.
LocalBackupDecodeResult decodeLocalBackup(Uint8List bytes) {
  if (bytes.lengthInBytes > kMaxLocalBackupBytes) {
    return const LocalBackupDecodeResult.fail(
      LocalBackupFailure(
        LocalBackupFailureCode.tooLarge,
        'Tệp vượt quá giới hạn 8 MiB',
      ),
    );
  }
  String text;
  try {
    text = utf8.decode(bytes, allowMalformed: false);
  } catch (_) {
    return const LocalBackupDecodeResult.fail(
      LocalBackupFailure(
        LocalBackupFailureCode.invalidUtf8,
        'Tệp không phải UTF-8 hợp lệ',
      ),
    );
  }
  Object? root;
  try {
    root = jsonDecode(text);
  } catch (_) {
    return const LocalBackupDecodeResult.fail(
      LocalBackupFailure(
        LocalBackupFailureCode.invalidJson,
        'Tệp JSON bị hỏng',
      ),
    );
  }
  if (root is! Map) {
    return const LocalBackupDecodeResult.fail(
      LocalBackupFailure(
        LocalBackupFailureCode.malformedEnvelope,
        'Cấu trúc tệp không đúng',
      ),
    );
  }
  final map = root.map((key, value) => MapEntry(key.toString(), value));
  if (map['format'] != kLocalBackupFormat) {
    return const LocalBackupDecodeResult.fail(
      LocalBackupFailure(
        LocalBackupFailureCode.unsupportedFormat,
        'Không phải tệp sao lưu cục bộ In4Up',
      ),
    );
  }
  final rawVersion = map['version'];
  if (rawVersion is! int || rawVersion != kLocalBackupVersion) {
    return const LocalBackupDecodeResult.fail(
      LocalBackupFailure(
        LocalBackupFailureCode.unsupportedVersion,
        'Phiên bản tệp sao lưu không được hỗ trợ',
      ),
    );
  }
  final rawCreatedAt = map['createdAt'];
  DateTime createdAt;
  try {
    createdAt = rawCreatedAt is String
        ? DateTime.parse(rawCreatedAt).toUtc()
        : DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  } catch (_) {
    return const LocalBackupDecodeResult.fail(
      LocalBackupFailure(
        LocalBackupFailureCode.malformedEnvelope,
        'Thời điểm xuất không hợp lệ',
      ),
    );
  }
  final rawSections = map['sections'];
  if (rawSections is! Map) {
    return const LocalBackupDecodeResult.fail(
      LocalBackupFailure(
        LocalBackupFailureCode.malformedEnvelope,
        'Thiếu phần dữ liệu',
      ),
    );
  }

  final sections = <String, List<LocalBackupRecord>>{};
  var total = 0;
  for (final entry in rawSections.entries) {
    final sectionId = entry.key.toString();
    if (LocalBackupSection.fromId(sectionId) == null) {
      return LocalBackupDecodeResult.fail(
        LocalBackupFailure(
          LocalBackupFailureCode.unknownSection,
          'Phần dữ liệu lạ: $sectionId',
        ),
      );
    }
    final list = entry.value;
    if (list is! List) {
      return const LocalBackupDecodeResult.fail(
        LocalBackupFailure(
          LocalBackupFailureCode.malformedEnvelope,
          'Danh sách bản ghi không hợp lệ',
        ),
      );
    }
    final records = <LocalBackupRecord>[];
    for (final item in list) {
      total++;
      if (total > kMaxLocalBackupRecords) {
        return const LocalBackupDecodeResult.fail(
          LocalBackupFailure(
            LocalBackupFailureCode.tooManyRecords,
            'Tệp có quá nhiều bản ghi',
          ),
        );
      }
      if (item is! Map) {
        return const LocalBackupDecodeResult.fail(
          LocalBackupFailure(
            LocalBackupFailureCode.malformedEnvelope,
            'Bản ghi không hợp lệ',
          ),
        );
      }
      final record = item.map((key, value) => MapEntry(key.toString(), value));
      final id = record['id'];
      final data = record['data'];
      final fingerprint = record['fingerprint'];
      if (id is! String ||
          id.isEmpty ||
          id.length > kMaxLocalBackupIdLength ||
          data is! Map ||
          fingerprint is! String) {
        return const LocalBackupDecodeResult.fail(
          LocalBackupFailure(
            LocalBackupFailureCode.malformedEnvelope,
            'Bản ghi thiếu id hoặc dữ liệu',
          ),
        );
      }
      final typedData = data.map(
        (key, value) => MapEntry(key.toString(), value),
      );
      if (kSecretKeyPattern.hasMatch(id) || containsSecretKey(typedData)) {
        return const LocalBackupDecodeResult.fail(
          LocalBackupFailure(
            LocalBackupFailureCode.secretDetected,
            'Tệp chứa khoá hoặc dữ liệu nhạy cảm — đã từ chối',
          ),
        );
      }
      if (sectionId == LocalBackupSection.safeSettings.id &&
          (findSecretValue(typedData['value']) != null)) {
        return const LocalBackupDecodeResult.fail(
          LocalBackupFailure(
            LocalBackupFailureCode.secretDetected,
            'Tệp chứa giá trị cài đặt nhạy cảm — đã từ chối',
          ),
        );
      }
      final computed = fingerprintOf(typedData);
      if (computed != fingerprint) {
        return const LocalBackupDecodeResult.fail(
          LocalBackupFailure(
            LocalBackupFailureCode.fingerprintMismatch,
            'Dữ liệu bản ghi không khớp dấu vân tay',
          ),
        );
      }
      final recordObj = LocalBackupRecord(
        id: id,
        data: typedData,
        fingerprint: computed,
      );
      if (utf8.encode(recordObj.canonicalJson).length >
          kMaxLocalBackupRecordBytes) {
        return const LocalBackupDecodeResult.fail(
          LocalBackupFailure(
            LocalBackupFailureCode.recordTooLarge,
            'Một bản ghi vượt quá giới hạn kích thước',
          ),
        );
      }
      records.add(recordObj);
    }
    sections[sectionId] = records;
  }

  return LocalBackupDecodeResult.ok(
    LocalBackupEnvelope(
      version: rawVersion,
      createdAt: createdAt,
      sections: sections,
      skippedRecords: (map['skippedRecords'] as num?)?.toInt() ?? 0,
    ),
  );
}

/// So sánh tệp sao lưu với ảnh chụp hiện trạng trên máy để lập báo cáo xem trước.
///
/// [localSections] là ảnh chụp `section.id → {id: canonicalJson}` của các kho
/// đang có trên máy; hàm KHÔNG ghi bất kỳ thứ gì.
LocalBackupPreview buildLocalBackupPreview({
  required LocalBackupEnvelope envelope,
  required Map<String, Map<String, String>> localSections,
}) {
  final counts = <String, int>{};
  final newIds = <String>[];
  final identicalIds = <String>[];
  final conflicts = <LocalBackupConflict>[];

  for (final entry in envelope.sections.entries) {
    final sectionId = entry.key;
    counts[sectionId] = entry.value.length;
    final local = localSections[sectionId] ?? const <String, String>{};
    for (final record in entry.value) {
      final key = '$sectionId:${record.id}';
      final localCanonical = local[record.id];
      if (localCanonical == null) {
        newIds.add(key);
      } else if (localCanonical == record.canonicalJson) {
        identicalIds.add(key);
      } else {
        conflicts.add(
          LocalBackupConflict(
            section: sectionId,
            id: record.id,
            localFingerprint: fingerprintOf(
              (jsonDecode(localCanonical) as Map).map(
                (k, v) => MapEntry(k.toString(), v),
              ),
            ),
            incomingFingerprint: record.fingerprint,
          ),
        );
      }
    }
  }
  return LocalBackupPreview(
    counts: counts,
    newIds: newIds,
    identicalIds: identicalIds,
    conflicts: conflicts,
    skippedRecords: envelope.skippedRecords,
    restoreWriteEnabled: false,
  );
}

/// Kế hoạch gộp bảo thủ: chỉ id mới, không xoá, không ghi đè, chưa áp dụng.
LocalBackupMergePlan buildConservativeMergePlan({
  required LocalBackupEnvelope envelope,
  required Map<String, Map<String, String>> localSections,
}) {
  final preview =
      buildLocalBackupPreview(envelope: envelope, localSections: localSections);
  final newKeys = preview.newIds.toSet();
  final additive = <LocalBackupRecord>[];
  for (final entry in envelope.sections.entries) {
    for (final record in entry.value) {
      if (newKeys.contains('${entry.key}:${record.id}')) {
        additive.add(record);
      }
    }
  }
  return LocalBackupMergePlan(
    additiveOnly: additive,
    conflicts: preview.conflicts,
  );
}
