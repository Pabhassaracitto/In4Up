// lib/features/backup/services/local_backup_service.dart
//
// BACKUP-LOCAL-SAFE-001 · THƯ-33 — Tầng I/O cục bộ của sao lưu an toàn.
//
// Chỉ đọc các kho Hive được phép, chỉ ghi qua cổng xuất ADR-0029
// (`ExportDestinationService`: `.part` → flush → rename, không đè tệp cũ),
// khôi phục CHỈ THÊM MỚI sau xác nhận, có nhật ký fail-closed, KHÔNG gọi mạng.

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
import 'local_backup_write_gate.dart';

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
        envelope = null,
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
    ...LocalBackupService.readableJsonBoxes,
    LocalBackupService.vocabularyMetaBox,
    LocalBackupService.settingsBox,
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
  Future<bool> putIfAbsent(String section, String id, Object? value) =>
      LocalBackupWriteGate.instance.runRestore(() async {
        final box = _box(section);
        if (box == null) {
          throw StateError('Box not open: $section');
        }
        // KHÔNG await giữa kiểm tra và `box.put`: Hive mở transaction đồng bộ
        // trong `keystore.beginTransaction`, cổng khoá mọi luồng ghi khác.
        if (box.containsKey(id)) return false;
        await box.put(id, value);
        return true;
      });

  @override
  Future<bool> deleteIfMatches(
    String section,
    String id,
    String expectedFingerprint,
  ) =>
      LocalBackupWriteGate.instance.runRestore(() async {
        final box = _box(section);
        if (box == null || !box.containsKey(id)) return false;
        final current = box.get(id);
        if (storedValueFingerprint(current) != expectedFingerprint) return false;
        // KHÔNG await giữa đọc và `box.delete`: chỉ xoá đúng nội dung mình ghi.
        await box.delete(id);
        return true;
      });

  @override
  Future<void> flush() async {
    for (final section in _allowedSections) {
      await _box(section)?.flush();
    }
  }
}

/// Nhật ký trên đĩa, nằm trong thư mục riêng của app (KHÔNG phải nơi xuất công
/// khai), chỉ chứa `{state, section, id, fingerprint}` — không chứa nội dung.
/// Ghi nguyên tử qua `.part` → flush → rename.
class FileLocalRestoreJournalStore implements LocalRestoreJournalStore {
  FileLocalRestoreJournalStore(this.directory)
      : _file = File('${directory.path}/in4up_restore_journal.json');

  final Directory directory;
  final File _file;

  @override
  Future<String?> read() async {
    // Dọn tệp tạm `.part` còn sót sau crash khi ghi nhật ký (chỉ chứa fingerprint).
    final part = File('${_file.path}.part');
    if (part.existsSync()) {
      try {
        await part.delete();
      } catch (_) {}
    }
    if (!_file.existsSync()) return null;
    return _file.readAsString();
  }

  @override
  Future<void> write(String contents) async {
    await directory.create(recursive: true);
    final temp = File('${_file.path}.part');
    await temp.writeAsString(contents, flush: true);
    await temp.rename(_file.path);
  }

  @override
  Future<bool> delete() async {
    if (!_file.existsSync()) return true;
    await _file.delete();
    return true;
  }
}

class LocalBackupService {
  LocalBackupService({
    ExportDestinationService? destinationService,
    Future<Directory> Function()? tempDirProvider,
    LocalBackupTarget? restoreTarget,
    Directory? journalDirectory,
    LocalRestoreJournalStore? journalStore,
  })  : _destinationService =
            destinationService ?? ExportDestinationService.instance,
        _tempDirProvider =
            tempDirProvider ?? getApplicationDocumentsDirectory,
        _restoreTarget = restoreTarget ?? HiveLocalBackupTarget(),
        _journalDirectory = journalDirectory,
        _journalStore = journalStore;

  final ExportDestinationService _destinationService;
  final Future<Directory> Function() _tempDirProvider;
  final LocalBackupTarget _restoreTarget;
  final Directory? _journalDirectory;
  final LocalRestoreJournalStore? _journalStore;

  Future<LocalRestoreJournal> _journal() async => LocalRestoreJournal(
        _journalStore ??
            FileLocalRestoreJournalStore(
              _journalDirectory ?? await _tempDirProvider(),
            ),
      );

  /// Các kho Hive được phép đọc. KHÔNG mở `firebase_rest_auth`, `ai_provider*`
  /// hay bất kỳ kho nào chứa khoá/token.
  static const List<String> readableJsonBoxes = <String>[
    'vocabulary_v2',
    'concept_nodes_v1',
    'saved_words',
  ];

  static const String vocabularyMetaBox = 'vocabulary_meta';
  static const String settingsBox = 'settings';

  /// Chụp các kho dạng `id → rawJson` (đã bỏ qua bản ghi hỏng).
  Map<String, Map<String, String>> collectRawSections() {
    final result = <String, Map<String, String>>{};

    for (final boxName in readableJsonBoxes) {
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
    final meta = _safeBox<String>(vocabularyMetaBox);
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
      result[vocabularyMetaBox] = section;
    }

    return result;
  }

  /// Chụp cài đặt thô; [LocalBackupBuilder] lọc qua danh sách TRẮNG.
  Map<String, Object?> collectRawSettings() {
    final box = _safeBox(settingsBox);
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

  /// Kiểm tra nhật ký khi mở màn hình / trước khi áp dụng.
  /// FAIL CLOSED: trạng thái `pending`/`aborted`/`corrupt`/`ioError` khoá ghi mới
  /// và KHÔNG tự xoá dữ liệu; `committed` chỉ dọn tệp nhật ký, không đụng khoá.
  Future<LocalRestoreRecovery> recoverInterruptedRestore() =>
      _journal().then((journal) => journal.recoverOnRestart());

  /// Người dùng chủ động bỏ qua nhật ký gián đoạn: xoá nhật ký, GIỮ NGUYÊN dữ liệu.
  Future<bool> acknowledgeInterruptedJournal() =>
      _journal().then((journal) => journal.acknowledgeInterrupted());

  /// Áp dụng vé xác nhận: CHỈ thêm các id mới qua `putIfAbsent` nguyên tử
  /// (`LocalBackupWriteGate`), không ghi đè, không xoá dữ liệu có sẵn. Nhật ký
  /// `pending` được ghi trước khi đụng Hive; lỗi giữa chừng rollback CHỈ các
  /// khoá chính phiên này đã thêm qua `deleteIfMatches` nguyên tử; sau flush
  /// thành công mới đánh dấu `committed` rồi xoá nhật ký.
  Future<LocalRestoreOutcome> applyConfirmation(
    LocalRestoreConfirmation confirmation, {
    LocalBackupTarget? target,
  }) async {
    final store = target ?? _restoreTarget;
    final journal = await _journal();
    final recovery = await journal.recoverOnRestart();
    final skippedBase =
        confirmation.skippedConflicts + confirmation.skippedIdentical;
    if (!recovery.canApplyNewRestore) {
      return LocalRestoreOutcome(
        kind: LocalRestoreOutcomeKind.blocked,
        appliedCount: 0,
        rolledBackCount: 0,
        skippedCount: skippedBase,
        failure: recovery.failure ?? recovery.state.name,
      );
    }
    if (confirmation.isEmpty) {
      return LocalRestoreOutcome(
        kind: LocalRestoreOutcomeKind.applied,
        appliedCount: 0,
        rolledBackCount: 0,
        skippedCount: skippedBase,
      );
    }

    final applied = <LocalRestoreItem>[];
    var skipped = skippedBase;
    try {
      final planned = <LocalRestoreItem>[];
      for (final item in confirmation.items) {
        if (await store.contains(item.section, item.id)) {
          skipped++;
        } else {
          planned.add(item);
        }
      }
      await journal.start(planned);
      for (final item in planned) {
        // `putIfAbsent` NGUYÊN TỬ: kiểm tra và thêm trong cùng vùng khoá; nếu
        // tác vụ khác vừa thêm id này thì trả false, TUYỆT ĐỐI không ghi đè.
        if (await store.putIfAbsent(
          item.section,
          item.id,
          item.storedValue,
        )) {
          applied.add(item);
        } else {
          skipped++;
        }
      }
      await store.flush();
      await journal.markCommitted();
      bool cleared = false;
      try {
        cleared = await journal.tryClear();
      } catch (_) {
        // Đã commit bền vững: lỗi xoá tệp nhật ký KHÔNG rollback dữ liệu đã
        // khôi phục; lần mở sau thấy `committed` sẽ chỉ dọn tệp, không xoá khoá.
        cleared = false;
      }
      return LocalRestoreOutcome(
        kind: LocalRestoreOutcomeKind.applied,
        appliedCount: applied.length,
        rolledBackCount: 0,
        skippedCount: skipped,
        journalClearFailed: !cleared,
      );
    } catch (error) {
      var rolledBack = 0;
      var mismatch = false;
      for (final item in applied.reversed) {
        try {
          // `deleteIfMatches` NGUYÊN TỬ: chỉ xoá nếu nội dung mình vừa ghi vẫn
          // còn đúng dấu vân tay; nếu bên khác đã sửa ⇒ fail closed, KHÔNG xoá.
          final removed = await store.deleteIfMatches(
            item.section,
            item.id,
            item.fingerprint,
          );
          if (!removed) {
            // Khoá đã biến mất (không cần xoá) hay bên khác sửa (mismatch)?
            // Nếu bên khác sửa, fail closed; nếu đã mất thì vẫn coi là đã dọn.
            if (await store.contains(item.section, item.id)) {
              mismatch = true;
              break;
            }
            continue;
          }
          rolledBack++;
        } catch (_) {
          mismatch = true;
          break;
        }
      }
      if (!mismatch) {
        try {
          await store.flush();
        } catch (_) {
          mismatch = true;
        }
      }
      await journal.markAborted();
      return LocalRestoreOutcome(
        kind: LocalRestoreOutcomeKind.failed,
        appliedCount: applied.length - rolledBack,
        rolledBackCount: rolledBack,
        skippedCount: skipped,
        rollbackIncomplete: mismatch,
        failure: error,
      );
    }
  }
}
