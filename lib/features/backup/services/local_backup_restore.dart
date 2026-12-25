// lib/features/backup/services/local_backup_restore.dart
//
// BACKUP-LOCAL-SAFE-001 · THƯ-33 — Khôi phục CHỈ THÊM MỚI, fail-closed.
//
// Nguyên tắc an toàn (theo rà soát của HUB 2026-12-25):
//   * Không bao giờ ghi đè / xoá một id đã tồn tại; trùng & xung đột bỏ qua.
//   * Nhật ký CHỈ lưu `section`, `id` và dấu vân tay ngắn (<byteLen>:<fnv1a32>)
//     — KHÔNG lưu JSON chuẩn hoá, nội dung từ vựng hay bí mật (tối thiểu dữ liệu).
//   * Nhật ký có trạng thái bền vững: `pending` → `committed`; `committed` không
//     bao giờ được rollback; `pending`/hỏng/lỗi I/O ⇒ FAIL CLOSED: khoá ghi mới
//     và KHÔNG TỰ XOÁ bất cứ khoá nào (kể cả sau restart).
//   * Rollback trong cùng phiên dùng `deleteIfMatches` nguyên tử: chỉ xoá các
//     khoá chính phiên này đã `putIfAbsent` thành công và vẫn giữ đúng dấu vân
//     tay; nếu bên khác đã sửa thì fail closed, không xoá.

library;

import 'dart:convert';
import 'dart:typed_data';

import 'local_backup_schema.dart';

/// Đối tượng lưu trữ đích của khôi phục (mặc định là Hive; fixture trong test).
/// Cấm gọi `put`/`delete` rời rạc: mọi thay đổi phải là thao tác có điều kiện
/// NGUYÊN TỬ để loại trừ race contains→put và read→delete với tác vụ khác.
abstract class LocalBackupTarget {
  Future<bool> contains(String section, String id);
  Future<Object?> read(String section, String id);

  /// CHỈ thêm khi `id` chưa tồn tại; trả `true` nếu chính lệnh này đã thêm.
  /// Không bao giờ ghi đè bản ghi của tác vụ khác.
  Future<bool> putIfAbsent(String section, String id, Object? value);

  /// CHỈ xoá khi giá trị hiện tại vẫn khớp dấu vân tay của chính phiên này;
  /// trả `true` nếu đã xoá, `false` nếu khoá biến mất hoặc bên khác đã sửa.
  Future<bool> deleteIfMatches(
    String section,
    String id,
    String expectedFingerprint,
  );

  Future<void> flush();
}

/// Dấu vân tay của GIÁ TRỊ LƯU TRONG BOX (không phải bản ghi JSON của tệp).
/// Chỉ là `<byteLength>:<fnv1a32>` — đủ để đối chiếu trong phiên, không chứa
/// nội dung người dùng để ghi vào nhật ký.
String storedValueFingerprint(Object? storedValue) {
  final bytes = utf8.encode(canonicalJsonEncode(storedValue));
  return '${bytes.length}:${fnv1a32(bytes).toRadixString(16)}';
}

/// Giá trị cần ghi vào một kho/box cho một bản ghi đã giải mã.
Object? storedValueFor(String section, Map<String, Object?> data) {
  if (section == LocalBackupSection.vocabularyMeta.id) {
    return jsonEncode(data['values'] ?? const <Object?>[]);
  }
  if (section == LocalBackupSection.safeSettings.id) {
    return data['value'];
  }
  return jsonEncode(data);
}

/// Một bản ghi chỉ được thêm mới sau khi người dùng ĐÃ XÁC NHẬN xem trước.
class LocalRestoreItem {
  const LocalRestoreItem({
    required this.section,
    required this.id,
    required this.storedValue,
  });

  final String section;
  final String id;
  final Object? storedValue;

  String get fingerprint => storedValueFingerprint(storedValue);
}

/// Vé xác nhận: chỉ các id MỚI (không trùng, không xung đột), không xoá/không
/// ghi đè. [LocalBackupPreview] vẫn read-only; vé này mới cho phép ghi.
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

enum LocalRestoreOutcomeKind {
  applied,
  blocked,
  failed,
}

class LocalRestoreOutcome {
  const LocalRestoreOutcome({
    required this.kind,
    required this.appliedCount,
    required this.rolledBackCount,
    required this.skippedCount,
    this.rollbackIncomplete = false,
    this.journalClearFailed = false,
    this.failure,
  });

  final LocalRestoreOutcomeKind kind;
  final int appliedCount;
  final int rolledBackCount;
  final int skippedCount;
  final bool rollbackIncomplete;
  final bool journalClearFailed;
  final Object? failure;

  bool get isOk => kind == LocalRestoreOutcomeKind.applied;
}

/// Trạng thái nhật ký bền vững.
enum LocalRestoreJournalState {
  absent,
  pending,
  committed,
  aborted,
  corrupt,
  ioError,
}

/// Kết quả kiểm tra/khôi phục khi mở lại ứng dụng. KHÔNG BAO GIỜ tự xoá dữ liệu.
class LocalRestoreRecovery {
  const LocalRestoreRecovery({
    required this.state,
    required this.canApplyNewRestore,
    this.journalCleared = false,
    this.failure,
  });

  final LocalRestoreJournalState state;
  final bool canApplyNewRestore;
  final bool journalCleared;
  final Object? failure;
}

/// Lớp lưu trữ nhật ký có thể thay bằng fixture trong test để tái hiện lỗi
/// đọc/ghi/xoá tại từng điểm mà không cần chmod hay quyền root.
abstract class LocalRestoreJournalStore {
  Future<String?> read();
  Future<void> write(String contents);
  Future<bool> delete();
}

/// Nhật ký tối giản: chỉ `state` + danh sách `{section, id, fingerprint}`.
class LocalRestoreJournal {
  LocalRestoreJournal(this.store);

  final LocalRestoreJournalStore store;

  static LocalRestoreJournalState? _stateFromName(String name) {
    for (final value in LocalRestoreJournalState.values) {
      if (value.name == name) return value;
    }
    return null;
  }

  static _ParsedJournal _parse(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) throw const FormatException('journal not an object');
    final stateRaw = decoded['state'];
    if (stateRaw is! String) throw const FormatException('journal state missing');
    final state = _stateFromName(stateRaw);
    if (state == null) {
      throw const FormatException('journal state unknown');
    }
    if (state != LocalRestoreJournalState.pending &&
        state != LocalRestoreJournalState.committed &&
        state != LocalRestoreJournalState.aborted) {
      throw const FormatException('journal state unknown');
    }
    final entriesRaw = decoded['entries'];
    if (entriesRaw is! List) throw const FormatException('journal entries bad');
    final entries = <_JournalEntry>[];
    for (final item in entriesRaw) {
      if (item is! Map) throw const FormatException('journal entry bad');
      final section = item['section'];
      final id = item['id'];
      final fingerprint = item['fingerprint'];
      if (section is! String ||
          id is! String ||
          fingerprint is! String ||
          !LocalBackupSection.values.any((s) => s.id == section) ||
          !RegExp(r'^\d+:[0-9a-f]{1,8}$').hasMatch(fingerprint)) {
        throw const FormatException('journal entry invalid');
      }
      entries.add(
        _JournalEntry(section: section, id: id, fingerprint: fingerprint),
      );
    }
    return _ParsedJournal(state, entries);
  }

  static String _encode(
    LocalRestoreJournalState state,
    List<_JournalEntry> entries,
  ) =>
      jsonEncode(<String, Object?>{
        'state': state.name,
        'entries': [for (final e in entries) e.toJson()],
      });

  /// Đọc trạng thái nhật ký; mọi lỗi được phân loại rõ, không nuốt.
  Future<LocalRestoreJournalState> inspect() async {
    try {
      final parsed = await _readParsed();
      return parsed == null ? LocalRestoreJournalState.absent : parsed.state;
    } catch (_) {
      return LocalRestoreJournalState.ioError;
    }
  }

  Future<_ParsedJournal?> _readParsed() async {
    final raw = await store.read();
    if (raw == null) return null;
    final parsed = _parse(raw);
    return parsed.entries.isEmpty ? null : parsed;
  }

  /// Ghi trạng thái `pending` TRƯỚC khi sửa bất kỳ khoá Hive nào.
  Future<void> start(List<LocalRestoreItem> planned) async {
    if (planned.isEmpty) return;
    await store.write(
      _encode(
        LocalRestoreJournalState.pending,
        [
          for (final item in planned)
            _JournalEntry(
              section: item.section,
              id: item.id,
              fingerprint: item.fingerprint,
            ),
        ],
      ),
    );
  }

  /// Đánh dấu phiên đã cam kết sau khi flush thành công.
  Future<void> markCommitted() async {
    final parsed = await _readParsed();
    if (parsed == null) return;
    await store.write(_encode(LocalRestoreJournalState.committed, parsed.entries));
  }

  /// Đánh dấu phiên thất bại (để lần sau biết phải fail closed).
  Future<void> markAborted() async {
    try {
      final parsed = await _readParsed();
      if (parsed == null) return;
      await store.write(
        _encode(LocalRestoreJournalState.aborted, parsed.entries),
      );
    } catch (_) {
      // Giữ nguyên trạng thái pending — vẫn fail closed ở lần sau.
    }
  }

  /// Xoá nhật ký; trả `false` nếu không xoá được (KHÔNG nuốt lỗi).
  Future<bool> tryClear() => store.delete();

  /// Kiểm tra khi mở lại ứng dụng:
  ///   * `committed` → KHÔNG xoá khoá nào, chỉ dọn tệp nhật ký nếu có thể.
  ///   * `pending`/`aborted`/`corrupt`/`ioError` → FAIL CLOSED, không xoá,
  ///     khoá ghi mới; người dùng phải xác nhận bỏ qua nhật ký (giữ dữ liệu).
  Future<LocalRestoreRecovery> recoverOnRestart() async {
    _ParsedJournal? parsed;
    try {
      parsed = await _readParsed();
    } catch (error) {
      final isIo = error is! FormatException;
      return LocalRestoreRecovery(
        state: isIo
            ? LocalRestoreJournalState.ioError
            : LocalRestoreJournalState.corrupt,
        canApplyNewRestore: false,
        failure: error,
      );
    }
    if (parsed == null) {
      return LocalRestoreRecovery(
        state: LocalRestoreJournalState.absent,
        canApplyNewRestore: true,
        journalCleared: true,
      );
    }
    if (parsed.state == LocalRestoreJournalState.committed) {
      // Đã cam kết ⇒ tuyệt đối không xoá bản ghi đã khôi phục thành công,
      // kể cả khi tryClear() thất bại (lần sau overwrite nhật ký mới).
      final cleared = await tryClear();
      return LocalRestoreRecovery(
        state: LocalRestoreJournalState.committed,
        canApplyNewRestore: true,
        journalCleared: cleared,
      );
    }
    return LocalRestoreRecovery(
      state: parsed.state,
      canApplyNewRestore: false,
      journalCleared: false,
    );
  }

/// Người dùng chủ động bỏ qua nhật ký gián đoạn: xoá nhật ký, KHÔNG đụng dữ liệu.
  Future<bool> acknowledgeInterrupted() => tryClear();
}

class _ParsedJournal {
  const _ParsedJournal(this.state, this.entries);

  final LocalRestoreJournalState state;
  final List<_JournalEntry> entries;
}

class _JournalEntry {
  const _JournalEntry({
    required this.section,
    required this.id,
    required this.fingerprint,
  });

  final String section;
  final String id;
  final String fingerprint;

  Map<String, Object?> toJson() => <String, Object?>{
        'section': section,
        'id': id,
        'fingerprint': fingerprint,
      };
}

/// Extension (không phải thành viên interface) để adapter/test không bị bắt
/// triển khai thêm phương thức phụ trợ.
extension LocalBackupTargetInspect on LocalBackupTarget {
  Future<String?> canonicalOf(String section, String id) async {
    if (!await contains(section, id)) return null;
    return canonicalJsonEncode(await read(section, id));
  }
}
