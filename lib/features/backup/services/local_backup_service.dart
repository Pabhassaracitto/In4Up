// lib/features/backup/services/local_backup_service.dart
//
// BACKUP-LOCAL-SAFE-001 · THƯ-33 — Tầng I/O cục bộ của sao lưu an toàn.
//
// Chỉ đọc các kho Hive được phép, chỉ ghi qua cổng xuất ADR-0029
// (`ExportDestinationService`: `.part` → flush → rename, không đè tệp cũ),
// chỉ xem trước tệp nhập và KHÔNG BAO GIỜ ghi khôi phục, KHÔNG gọi mạng.

library;

import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:hive/hive.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/files/export_destination.dart';
import '../../../core/files/export_destination_service.dart';
import 'local_backup_restore.dart';
import 'local_backup_schema.dart';

/// Kết quả của một thao tác xuất/xem trước; thông điệp lỗi KHÔNG chứa nội dung
/// dữ liệu người dùng hay đường dẫn tệp nhạy cảm.
enum LocalBackupOutcomeKind {
  exported,
  preview,
  cancelled,
  tooLarge,
  invalidFile,
  permissionDenied,
  noSpace,
  writeFailed,
}

class LocalBackupOutcome {
  const LocalBackupOutcome.exported(this.savedFile)
      : kind = LocalBackupOutcomeKind.exported,
        preview = null,
        failure = null;
  const LocalBackupOutcome.preview(this.preview, {this.envelope})
      : kind = LocalBackupOutcomeKind.preview,
        savedFile = null,
        failure = null;
  const LocalBackupOutcome.error(this.kind, this.failure)
      : savedFile = null,
        preview = null,
        envelope = null;

  final LocalBackupOutcomeKind kind;
  final ExportSavedFile? savedFile;
  final LocalBackupPreview? preview;
  final LocalBackupEnvelope? envelope;
  final LocalBackupFailure? failure;

  bool get isOk =>
      kind == LocalBackupOutcomeKind.exported ||
      kind == LocalBackupOutcomeKind.preview;
}

/// Đích khôi phục mặc định: các box Hive đã mở (không mở box bí mật).
class HiveLocalBackupTarget implements LocalBackupTarget {
  static const _allowedSections = <String>[
    ..._readableJsonBoxes,
    _vocabularyMetaBox,
    _settingsBox,
  ];

  Box<dynamic>? _box(String section) {
    if (!_allowedSections.contains(section)) return null;
    try {
      return Hive.isBoxOpen(section) ? Hive.box<dynamic>(section) : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<bool> contains(String section, String id) async =>
      _box(section)?.containsKey(id) ?? false;

  @override
  Future<Object?> read(String section, String id) async =>
      _box(section)?.get(id);

  @override
  Future<void> put(String section, String id, Object? value) async {
    final box = _box(section);
    if (box == null) {
      throw StateError('Box not open: $section');
    }
    await box.put(id, value);
  }

  @override
  Future<void> delete(String section, String id) async {
    await _box(section)?.delete(id);
  }

  @override
  Future<void> flush() async {
    for (final section in _allowedSections) {
      await _box(section)?.flush();
    }
  }
}

class LocalBackupService {
  LocalBackupService({
    ExportDestinationService? destinationService,
    Future<Directory> Function()? tempDirProvider,
    LocalBackupTarget? restoreTarget,
    Directory? journalDirectory,
  })  : _destinationService =
            destinationService ?? ExportDestinationService.instance,
        _tempDirProvider =
            tempDirProvider ?? getApplicationDocumentsDirectory,
        _restoreTarget = restoreTarget ?? HiveLocalBackupTarget(),
        _journalDirectory = journalDirectory;

  final ExportDestinationService _destinationService;
  final Future<Directory> Function() _tempDirProvider;
  final LocalBackupTarget _restoreTarget;
  final Directory? _journalDirectory;

  Future<LocalRestoreJournal> _journal() async => LocalRestoreJournal(
        _journalDirectory ?? await _tempDirProvider(),
      );

  /// Các kho Hive được phép đọc. KHÔNG mở `firebase_rest_auth`, `ai_provider*`
  /// hay bất kỳ kho nào chứa khoá/token.
  static const List<String> _readableJsonBoxes = <String>[
    'vocabulary_v2',
    'concept_nodes_v1',
    'saved_words',
  ];

  static const String _vocabularyMetaBox = 'vocabulary_meta';
  static const String _settingsBox = 'settings';

  /// Chụp các kho dạng `id → rawJson` (đã bỏ qua bản ghi hỏng).
  Map<String, Map<String, String>> collectRawSections() {
    final result = <String, Map<String, String>>{};

    for (final boxName in _readableJsonBoxes) {
      final box = _safeBox<String>(boxName);
      if (box == null) continue;
      final section = <String, String>{};
      for (final entry in box.toMap().entries) {
        final raw = entry.value;
        if (raw is! String) continue;
        try {
          final decoded = jsonDecode(raw);
          if (decoded is! Map) continue;
        } catch (_) {
          continue;
        }
        section[entry.key.toString()] = raw;
      }
      result[boxName] = section;
    }

    // `vocabulary_meta` lưu các tập hợp dạng JSON list (`custom_languages`,
    // `custom_topics`) — chuẩn hoá thành bản ghi `{key, values}` để cùng lược đồ.
    final meta = _safeBox<String>(_vocabularyMetaBox);
    if (meta != null) {
      final section = <String, String>{};
      for (final entry in meta.toMap().entries) {
        final raw = entry.value;
        if (raw is! String) continue;
        Object? decoded;
        try {
          decoded = jsonDecode(raw);
        } catch (_) {
          continue;
        }
        if (decoded is! List) continue;
        final values = decoded
            .map((item) => item.toString())
            .where((item) => item.isNotEmpty)
            .toList();
        section[entry.key.toString()] = jsonEncode(
          <String, Object?>{'key': entry.key.toString(), 'values': values},
        );
      }
      result[_vocabularyMetaBox] = section;
    }

    return result;
  }

  /// Chụp cài đặt thô; [LocalBackupBuilder] lọc qua danh sách TRẮNG.
  Map<String, Object?> collectRawSettings() {
    final box = _safeBox(_settingsBox);
    if (box == null) return const <String, Object?>{};
    return box.toMap().map(
          (key, value) => MapEntry(key.toString(), value),
        );
  }

  Box<T>? _safeBox<T>(String name) {
    try {
      if (!Hive.isBoxOpen(name)) return null;
      return Hive.box<T>(name);
    } catch (_) {
      return null;
    }
  }

  /// Ảnh chụp chuẩn hoá (canonicalJson theo id) dùng để so sánh khi xem trước.
  Map<String, Map<String, String>> collectCanonicalLocalSections() {
    final rawSections = collectRawSections();
    final canonical = <String, Map<String, String>>{};
    rawSections.forEach((sectionId, records) {
      canonical[sectionId] = records.map((id, raw) {
        Object? decoded;
        try {
          decoded = jsonDecode(raw);
        } catch (_) {
          return MapEntry(id, '');
        }
        if (decoded is! Map) return MapEntry(id, '');
        final data = decoded.map(
          (key, value) => MapEntry(key.toString(), value),
        );
        return MapEntry(id, canonicalJsonEncode(data));
      });
    });
    // Cài đặt được phép cũng đối chiếu theo đúng dạng `{key, value}` của tệp
    // sao lưu để báo trùng/xung đột chính xác (không đụng khoá ngoài TRẮNG).
    canonical[LocalBackupSection.safeSettings.id] = <String, String>{
      for (final entry in collectRawSettings().entries)
        if (kSafeSettingKeys.contains(entry.key))
          entry.key: canonicalJsonEncode(
            <String, Object?>{'key': entry.key, 'value': entry.value},
          ),
    };
    return canonical;
  }

  /// Xuất tệp sao lưu tới nơi người dùng chủ động chọn (ADR-0029).
  ///
  /// Ghi tạm vào `.part` trong thư mục riêng của app → uỷ quyền cho
  /// `ExportDestinationService` ghi nguyên tử sang đích công khai → xoá tạm
  /// trong mọi trường hợp (kể cả lỗi giữa chừng / restart lần sau không để rác
  /// làm hỏng dữ liệu cũ).
  Future<LocalBackupOutcome> exportToDestination({
    required ExportDestinationSession session,
  }) async {
    try {
      final envelope = LocalBackupBuilder().build(
        rawSections: collectRawSections(),
        rawSettings: collectRawSettings(),
      );
      final bytes = utf8.encode(envelope.encode());
      if (bytes.lengthInBytes > kMaxLocalBackupBytes) {
        return LocalBackupOutcome.error(
          LocalBackupOutcomeKind.tooLarge,
          const LocalBackupFailure(
            LocalBackupFailureCode.tooLarge,
            'Dữ liệu sao lưu vượt quá 8 MiB',
          ),
        );
      }

      final stamp = DateTime.now()
          .toUtc()
          .toIso8601String()
          .replaceAll(':', '-')
          .replaceAll('.', '-');
      final tempDir = await _tempDirProvider();
      final tempFile = File('${tempDir.path}/in4up_local_backup_$stamp.part');
      try {
        await tempFile.writeAsBytes(bytes, flush: true);
        final saved = await _destinationService.exportLocalFile(
          sourceFile: tempFile,
          desiredFileName: 'in4up-local-backup-$stamp.json',
          destination: session.effectiveDestination,
          mimeType: 'application/json',
        );
        return LocalBackupOutcome.exported(saved);
      } finally {
        if (tempFile.existsSync()) {
          try {
            await tempFile.delete();
          } catch (_) {
            // Tệp tạm nằm trong thư mục riêng của app; không ảnh hưởng dữ liệu cũ.
          }
        }
      }
    } on FileSystemException catch (e) {
      final message = e.message.toLowerCase();
      if (message.contains('permission denied') ||
          message.contains('access denied') ||
          message.contains('quyền')) {
        return LocalBackupOutcome.error(
          LocalBackupOutcomeKind.permissionDenied,
          const LocalBackupFailure(
            LocalBackupFailureCode.ioPermissionDenied,
            'Không có quyền ghi',
          ),
        );
      }
      if (message.contains('no space') || message.contains('enospc')) {
        return LocalBackupOutcome.error(
          LocalBackupOutcomeKind.noSpace,
          const LocalBackupFailure(
            LocalBackupFailureCode.ioNoSpace,
            'Hết dung lượng',
          ),
        );
      }
      return LocalBackupOutcome.error(
        LocalBackupOutcomeKind.writeFailed,
        const LocalBackupFailure(
          LocalBackupFailureCode.ioWriteFailed,
          'Ghi tệp thất bại',
        ),
      );
    } catch (_) {
      // KHÔNG log lỗi kèm nội dung dữ liệu (THƯ-33: không ghi bí mật vào log).
      return LocalBackupOutcome.error(
        LocalBackupOutcomeKind.writeFailed,
        const LocalBackupFailure(
          LocalBackupFailureCode.ioWriteFailed,
          'Xuất sao lưu thất bại',
        ),
      );
    }
  }

  /// Chọn tệp `.json` và kiểm tra/xem trước — TUYỆT ĐỐI không ghi vào máy.
  Future<LocalBackupOutcome> pickAndPreview() async {
    FilePickerResult? picked;
    try {
      picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
    } catch (_) {
      return LocalBackupOutcome.error(
        LocalBackupOutcomeKind.writeFailed,
        const LocalBackupFailure(
          LocalBackupFailureCode.ioWriteFailed,
          'Không mở được bộ chọn tệp',
        ),
      );
    }
    if (picked == null || picked.files.isEmpty) {
      return LocalBackupOutcome.error(
        LocalBackupOutcomeKind.cancelled,
        const LocalBackupFailure(
          LocalBackupFailureCode.ioCancelled,
          'Đã huỷ',
        ),
      );
    }
    final path = picked.files.single.path;
    if (path == null) {
      return LocalBackupOutcome.error(
        LocalBackupOutcomeKind.cancelled,
        const LocalBackupFailure(
          LocalBackupFailureCode.ioCancelled,
          'Đã huỷ',
        ),
      );
    }
    try {
      final file = File(path);
      final length = file.lengthSync();
      if (length > kMaxLocalBackupBytes) {
        return LocalBackupOutcome.error(
          LocalBackupOutcomeKind.tooLarge,
          const LocalBackupFailure(
            LocalBackupFailureCode.tooLarge,
            'Tệp vượt quá giới hạn 8 MiB',
          ),
        );
      }
      final decoded = decodeLocalBackup(await file.readAsBytes());
      if (!decoded.isOk) {
        return LocalBackupOutcome.error(
          LocalBackupOutcomeKind.invalidFile,
          decoded.failure!,
        );
      }
      final preview = buildLocalBackupPreview(
        envelope: decoded.envelope!,
        localSections: collectCanonicalLocalSections(),
      );
      return LocalBackupOutcome.preview(preview, envelope: decoded.envelope);
    } on FileSystemException catch (_) {
      return LocalBackupOutcome.error(
        LocalBackupOutcomeKind.permissionDenied,
        const LocalBackupFailure(
          LocalBackupFailureCode.ioPermissionDenied,
          'Không đọc được tệp đã chọn',
        ),
      );
    } catch (_) {
      return LocalBackupOutcome.error(
        LocalBackupOutcomeKind.invalidFile,
        const LocalBackupFailure(
          LocalBackupFailureCode.invalidJson,
          'Không đọc được tệp sao lưu',
        ),
      );
    }
  }

  /// Được gọi khi mở màn hình / trước khi áp dụng: dọn phần ghi dở của phiên
  /// trước sau gián đoạn hoặc restart, chỉ xoá đúng nội dung đã tự thêm.
  Future<int> recoverInterruptedRestore({
    LocalBackupTarget? target,
  }) async {
    try {
      final journal = await _journal();
      return await journal.recover(target ?? _restoreTarget);
    } catch (_) {
      return 0;
    }
  }

  /// Áp dụng vé xác nhận: CHỈ thêm các id mới, không ghi đè, không xoá dữ liệu
  /// có sẵn. Ghi nhật ký trước khi sửa Hive; rollback ngược khi có lỗi giữa
  /// chừng và để lại nhật ký nếu rollback không xong để lần sau tự hồi phục.
  Future<LocalRestoreOutcome> applyConfirmation(
    LocalRestoreConfirmation confirmation, {
    LocalBackupTarget? target,
  }) async {
    final store = target ?? _restoreTarget;
    final journal = await _journal();
    final recovered = await journal.recover(store);
    if (confirmation.isEmpty) {
      return LocalRestoreOutcome(
        kind: LocalRestoreOutcomeKind.recovered,
        appliedCount: 0,
        rolledBackCount: 0,
        skippedCount: confirmation.skippedConflicts +
            confirmation.skippedIdentical,
        recoveredCount: recovered,
      );
    }

    final applied = <LocalRestoreItem>[];
    var skipped = confirmation.skippedConflicts +
        confirmation.skippedIdentical;
    try {
      // Ghi nhật ký MỘT LẦN trước bất kỳ thay đổi Hive nào (O(1) file I/O).
      // Các id đã có từ trước bị loại khỏi nhật ký ⇒ không bao giờ bị xoá.
      final planned = <LocalRestoreItem>[];
      for (final item in confirmation.items) {
        if (await store.contains(item.section, item.id)) {
          skipped++;
        } else {
          planned.add(item);
        }
      }
      await journal.write(planned);
      for (final item in planned) {
        // Kiểm lại ngay trước khi ghi: nếu tiến trình khác vừa thêm id này thì
        // bỏ qua, TUYỆT ĐỐI không ghi đè.
        if (await store.contains(item.section, item.id)) {
          skipped++;
          continue;
        }
        await store.put(item.section, item.id, item.storedValue);
        applied.add(item);
      }
      await store.flush();
      await journal.clear();
      return LocalRestoreOutcome(
        kind: LocalRestoreOutcomeKind.applied,
        appliedCount: applied.length,
        rolledBackCount: 0,
        skippedCount: skipped,
        recoveredCount: recovered,
      );
    } catch (error) {
      var rolledBack = 0;
      for (final item in applied.reversed) {
        try {
          if (!await store.contains(item.section, item.id)) continue;
          final current = await store.readCanonical(item.section, item.id);
          if (current != item.storedCanonical) continue;
          await store.delete(item.section, item.id);
          rolledBack++;
        } catch (_) {
          // Giữ lại nhật ký để recoverInterruptedRestore xử lý lần sau.
          return LocalRestoreOutcome(
            kind: LocalRestoreOutcomeKind.failed,
            appliedCount: applied.length - rolledBack,
            rolledBackCount: rolledBack,
            skippedCount: skipped,
            recoveredCount: recovered,
            failure: error,
          );
        }
      }
      try {
        await store.flush();
        await journal.clear();
      } catch (_) {
        // Nhật ký còn sót lại cũng vô hại: recover chỉ xoá nội dung khớp y hệt.
      }
      return LocalRestoreOutcome(
        kind: LocalRestoreOutcomeKind.failed,
        appliedCount: applied.length - rolledBack,
        rolledBackCount: rolledBack,
        skippedCount: skipped,
        recoveredCount: recovered,
        failure: error,
      );
    }
  }
}
