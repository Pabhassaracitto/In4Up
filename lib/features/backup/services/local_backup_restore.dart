// lib/features/backup/services/local_backup_restore.dart
//
// BACKUP-LOCAL-SAFE-001 · THƯ-33 — Khôi phục CHỈ THÊM MỚI, có nhật ký rollback.
//
// Bảo đảm:
//   * Không bao giờ ghi đè hay xoá một id đã tồn tại trên máy.
//   * Mọi khoá sẽ thêm được ghi vào nhật ký `in4up_restore_journal.json` TRƯỚC
//     khi ghi Hive. Nếu lỗi giữa chừng: rollback ngược các khoá vừa thêm trong
//     cùng phiên; nếu tiến trình chết (restart): lần khởi động/áp dụng tiếp theo
//     đọc nhật ký và chỉ xoá khoá nào còn đúng nội dung đã ghi (nếu người dùng
//     đã sửa khoá đó sau khi gián đoạn thì GIỮ NGUYÊN).
//   * Nhật ký chỉ chứa section/id/dấu vân tay nội dung — KHÔNG chứa dữ liệu
//     người dùng hay bí mật; tệp nhập đã qua `decodeLocalBackup` (chặn secret).

library;

import 'dart:convert';
import 'dart:io';

import 'local_backup_schema.dart';

/// Đối tượng lưu trữ đích của khôi phục. Mặc định là Hive; có thể thay bằng
/// fixture trong test để kiểm thử gián đoạn / restart mà không đụng dữ liệu thật.
abstract class LocalBackupTarget {
  Future<bool> contains(String section, String id);
  Future<Object?> read(String section, String id);
  Future<void> put(String section, String id, Object? value);
  Future<void> delete(String section, String id);
  Future<void> flush();

  /// Giá trị hiện tại dạng chuẩn hoá để đối chiếu khi rollback sau restart.
  Future<String?> readCanonical(String section, String id) async {
    if (!await contains(section, id)) return null;
    return canonicalJsonEncode(await read(section, id));
  }
}

/// Giá trị cần ghi vào một kho/box cho một bản ghi đã giải mã.
Object? storedValueFor(String section, Map<String, Object?> data) {
  switch (section) {
    case LocalBackupSection.vocabularyMeta:
      return jsonEncode(data['values'] ?? const <Object?>[]);
    case LocalBackupSection.safeSettings:
      return data['value'];
    default:
      return jsonEncode(data);
  }
}

/// Dạng chuẩn hoá của giá trị lưu trong box — dùng để đối chiếu khi rollback
/// sau restart (không xoá nếu người dùng đã sửa sau đó).
String storedCanonicalFor(String section, Map<String, Object?> data) =>
    canonicalJsonEncode(storedValueFor(section, data));

/// Một bản ghi chỉ được thêm mới sau khi người dùng ĐÃ XÁC NHẬN xem trước.
class LocalRestoreItem {
  const LocalRestoreItem({
    required this.section,
    required this.id,
    required this.storedValue,
    required this.storedCanonical,
  });

  final String section;
  final String id;
  final Object? storedValue;
  final String storedCanonical;
}

/// Vé xác nhận: chỉ các id MỚI (không trùng, không xung đột), không xoá/không
/// ghi đè. [preview] vẫn là read-only; vé này mới cho phép ghi.
class LocalRestoreConfirmation {
  const LocalRestoreConfirmation({
    required this.items,
    required this.skippedConflicts,
    required this.skippedIdentical,
    required this.createdAt,
  });

  final List<LocalRestoreItem> items;
  final int skippedConflicts;
  final int skippedIdentical;
  final DateTime createdAt;

  bool get isEmpty => items.isEmpty;
}

/// Từ kết quả xem trước + tệp đã giải mã, dựng vé xác nhận bảo thủ.
LocalRestoreConfirmation buildRestoreConfirmation({
  required LocalBackupEnvelope envelope,
  required LocalBackupPreview preview,
  DateTime? now,
}) {
  final newKeys = preview.newIds.toSet();
  final items = <LocalRestoreItem>[];
  for (final entry in envelope.sections.entries) {
    for (final record in entry.value) {
      if (!newKeys.contains('${entry.key}:${record.id}')) continue;
      items.add(
        LocalRestoreItem(
          section: entry.key,
          id: record.id,
          storedValue: storedValueFor(entry.key, record.data),
          storedCanonical: storedCanonicalFor(entry.key, record.data),
        ),
      );
    }
  }
  return LocalRestoreConfirmation(
    items: items,
    skippedConflicts: preview.conflicts.length,
    skippedIdentical: preview.identicalIds.length,
    createdAt: now ?? DateTime.now().toUtc(),
  );
}

enum LocalRestoreOutcomeKind { applied, recovered, failed, cancelled }

class LocalRestoreOutcome {
  const LocalRestoreOutcome({
    required this.kind,
    required this.appliedCount,
    required this.rolledBackCount,
    required this.skippedCount,
    required this.recoveredCount,
    this.failure,
  });

  final LocalRestoreOutcomeKind kind;
  final int appliedCount;
  final int rolledBackCount;

  /// Số id bị bỏ qua vì đã tồn tại (kể cả trùng/xung đột) hoặc không còn khớp
  /// khi đối chiếu lúc khôi phục sau gián đoạn.
  final int skippedCount;
  final int recoveredCount;
  final Object? failure;

  bool get isOk =>
      kind == LocalRestoreOutcomeKind.applied ||
      kind == LocalRestoreOutcomeKind.recovered;
}

class _JournalEntry {
  const _JournalEntry({
    required this.section,
    required this.id,
    required this.storedCanonical,
  });

  final String section;
  final String id;
  final String storedCanonical;

  Map<String, Object?> toJson() => <String, Object?>{
        'section': section,
        'id': id,
        'storedCanonical': storedCanonical,
      };

  static _JournalEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final section = raw['section'];
    final id = raw['id'];
    final canonical = raw['storedCanonical'];
    if (section is! String || id is! String || canonical is! String) {
      return null;
    }
    if (!LocalBackupSection.values.any((s) => s.id == section)) {
      return null;
    }
    return _JournalEntry(
      section: section,
      id: id,
      storedCanonical: canonical,
    );
  }
}

/// Nhật ký ghi trước khi sửa Hive (tệp tạm `.part` → flush → rename).
class LocalRestoreJournal {
  LocalRestoreJournal(this.directory)
      : _file = File('${directory.path}/in4up_restore_journal.json');

  final Directory directory;
  final File _file;

  Future<void> write(List<LocalRestoreItem> planned) async {
    if (planned.isEmpty) {
      await clear();
      return;
    }
    await directory.create(recursive: true);
    final temp = File('${_file.path}.part');
    final body = jsonEncode(<String, Object?>{
      'entries': [
        for (final item in planned)
          <String, Object?>{
            'section': item.section,
            'id': item.id,
            'storedCanonical': item.storedCanonical,
          },
      ],
    });
    await temp.writeAsString(body, flush: true);
    await temp.rename(_file.path);
  }

  Future<List<_JournalEntry>> read() async {
    if (!_file.existsSync()) return const <_JournalEntry>[];
    try {
      final decoded = jsonDecode(await _file.readAsString());
      if (decoded is! Map || decoded['entries'] is! List) return const [];
      return (decoded['entries'] as List)
          .map(_JournalEntry.fromJson)
          .whereType<_JournalEntry>()
          .toList();
    } catch (_) {
      // Nhật ký hỏng ⇒ không đoán xoá gì cả; chỉ bỏ qua nhật ký.
      return const <_JournalEntry>[];
    }
  }

  Future<void> clear() async {
    try {
      if (_file.existsSync()) await _file.delete();
    } catch (_) {
      // Không xoá được nhật ký thì lần sau vẫn đối chiếu an toàn theo nội dung.
    }
  }

  /// Khôi phục sau gián đoạn/restart: chỉ xoá khoá do phiên trước thêm vào và
  /// vẫn giữ nguyên nội dung y hệt; khoá đã bị người dùng sửa sau đó được GIỮ.
  Future<int> recover(LocalBackupTarget target, {String? onlySection}) async {
    final entries = await read();
    if (entries.isEmpty) return 0;
    var deleted = 0;
    for (final entry in entries.reversed) {
      if (onlySection != null && entry.section != onlySection) continue;
      try {
        if (!await target.contains(entry.section, entry.id)) continue;
        final raw = await target.readCanonical(entry.section, entry.id);
        if (raw != entry.storedCanonical) continue;
        await target.delete(entry.section, entry.id);
        deleted++;
      } catch (_) {
        // Không xoá được thì dừng, giữ lại nhật ký cho lần thử sau.
        return deleted;
      }
    }
    await target.flush();
    if (onlySection == null) await clear();
    return deleted;
  }
}

