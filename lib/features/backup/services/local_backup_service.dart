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
  const LocalBackupOutcome.preview(this.preview)
      : kind = LocalBackupOutcomeKind.preview,
        savedFile = null,
        failure = null;
  const LocalBackupOutcome.error(this.kind, this.failure)
      : savedFile = null,
        preview = null;

  final LocalBackupOutcomeKind kind;
  final ExportSavedFile? savedFile;
  final LocalBackupPreview? preview;
  final LocalBackupFailure? failure;

  bool get isOk =>
      kind == LocalBackupOutcomeKind.exported ||
      kind == LocalBackupOutcomeKind.preview;
}

class LocalBackupService {
  LocalBackupService({
    ExportDestinationService? destinationService,
    Future<Directory> Function()? tempDirProvider,
  })  : _destinationService =
            destinationService ?? ExportDestinationService.instance,
        _tempDirProvider =
            tempDirProvider ?? getApplicationDocumentsDirectory;

  final ExportDestinationService _destinationService;
  final Future<Directory> Function() _tempDirProvider;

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
      return LocalBackupOutcome.preview(preview);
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
}
