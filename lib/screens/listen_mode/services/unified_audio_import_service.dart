// lib/screens/listen_mode/services/unified_audio_import_service.dart
//
// LISTEN-LIB-UNIFY-001 (PLAN-056 · ADR-0054) — Cổng nhập âm thanh thống nhất
// cho ListenLibraryScreen và AudioLibraryDrawer.
//
// Hợp nhất:
//   1. Chọn 1 hoặc nhiều tệp âm thanh trong cùng một thao tác (`allowMultiple`).
//   2. Sao lưu bền vững qua `AudioImportService.instance.ensurePersistent`
//      (chống lỗi mất tệp cache `ENOENT`).
//   3. Tự động dò tệp lời phụ đề đi kèm cùng tên (`.lrc` / `.srt`) nằm cạnh
//      tệp gốc để sao chép sang cạnh tệp âm thanh bền vững (`sidecarLrcPath`)
//      cho `SourceArtifactStore.findLrc` tự nhận diện.

import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:in4up/core/language/localized_material.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import '../../../models/audio_queue_item.dart';
import '../../../providers/player_provider.dart';
import '../../../services/audio_import_service.dart';
import '../../../services/source_artifact_store.dart';
import '../widgets/playback_problem_snack.dart';

class ImportedAudioEntry {
  const ImportedAudioEntry({
    required this.persistentPath,
    required this.displayName,
    this.companionLrcPath,
  });

  final String persistentPath;
  final String displayName;
  final String? companionLrcPath;
}

class UnifiedAudioImportService {
  UnifiedAudioImportService({AudioImportService? audioImportService})
      : _audioImport = audioImportService ?? AudioImportService.instance;

  static final UnifiedAudioImportService instance =
      UnifiedAudioImportService();

  final AudioImportService _audioImport;

  /// Tìm tệp lời `.lrc` hoặc `.srt` cùng tên nằm cạnh [sourceAudioPath].
  ///
  /// Trả về đường dẫn tệp phụ đề đầu tiên tìm thấy, hoặc `null` nếu không có.
  static String? findCompanionSubtitleFile(String sourceAudioPath) {
    if (sourceAudioPath.trim().isEmpty) return null;
    try {
      final dir = Directory(p.dirname(sourceAudioPath));
      if (!dir.existsSync()) return null;
      final base = p.basenameWithoutExtension(sourceAudioPath).toLowerCase();
      if (base.isEmpty) return null;

      // Ưu tiên .lrc trước .srt.
      for (final ext in const ['.lrc', '.srt']) {
        final exact = File(p.join(dir.path, '${p.basenameWithoutExtension(sourceAudioPath)}$ext'));
        if (exact.existsSync()) return exact.path;
      }

      // So khớp không phân biệt hoa thường trong cùng thư mục.
      for (final entity in dir.listSync(followLinks: false)) {
        if (entity is! File) continue;
        final ext = p.extension(entity.path).toLowerCase();
        if (ext != '.lrc' && ext != '.srt') continue;
        if (p.basenameWithoutExtension(entity.path).toLowerCase() == base) {
          return entity.path;
        }
      }
    } catch (_) {
      // Thư mục cache/SAF không cho duyệt thì bỏ qua an toàn.
    }
    return null;
  }

  /// Chuyển đổi nội dung `.srt` đơn giản sang định dạng `.lrc` có mốc thời gian
  /// để trình phát âm thanh tự nạp lời đồng bộ.
  static String convertSrtToLrc(String srtContent) {
    final blocks = srtContent
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .split(RegExp(r'\n\s*\n'));
    final stampRe = RegExp(
      r'(\d{1,2}):(\d{2}):(\d{2})[,.](\d{1,3})\s*-->',
    );
    final out = StringBuffer();
    for (final block in blocks) {
      final lines = block
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .toList();
      if (lines.isEmpty) continue;
      RegExpMatch? match;
      var timeLineIdx = -1;
      for (var i = 0; i < lines.length; i++) {
        final m = stampRe.firstMatch(lines[i]);
        if (m != null) {
          match = m;
          timeLineIdx = i;
          break;
        }
      }
      if (match == null || timeLineIdx < 0) continue;
      final hours = int.tryParse(match.group(1)!) ?? 0;
      final minutes = (int.tryParse(match.group(2)!) ?? 0) + (hours * 60);
      final seconds = int.tryParse(match.group(3)!) ?? 0;
      final msRaw = match.group(4)!.padRight(3, '0').substring(0, 3);
      final cs = ((int.tryParse(msRaw) ?? 0) / 10).round().clamp(0, 99);
      final textLines = lines.sublist(timeLineIdx + 1);
      if (textLines.isEmpty) continue;
      final text = textLines
          .join(' ')
          .replaceAll(RegExp(r'<[^>]+>'), '')
          .trim();
      if (text.isEmpty) continue;
      final mm = minutes.toString().padLeft(2, '0');
      final ss = seconds.toString().padLeft(2, '0');
      final cc = cs.toString().padLeft(2, '0');
      out.writeln('[$mm:$ss.$cc]$text');
    }
    return out.toString();
  }

  /// Nếu có tệp phụ đề đi kèm ở thư mục nguồn, sao chép/chuyển thành sidecar
  /// `.lrc` cạnh `persistentAudioPath` (nếu chưa có).
  Future<String?> _attachCompanionSidecarIfPresent({
    required String sourceAudioPath,
    required String persistentAudioPath,
  }) async {
    final companion = findCompanionSubtitleFile(sourceAudioPath);
    if (companion == null) return null;
    try {
      final destLrcPath = SourceArtifactStore.sidecarLrcPath(persistentAudioPath);
      final destFile = File(destLrcPath);
      if (await destFile.exists()) return destLrcPath;

      final ext = p.extension(companion).toLowerCase();
      if (ext == '.lrc') {
        if (p.normalize(companion) != p.normalize(destLrcPath)) {
          await File(companion).copy(destLrcPath);
        }
        return destLrcPath;
      }
      if (ext == '.srt') {
        final raw = await File(companion).readAsString();
        final converted = convertSrtToLrc(raw);
        if (converted.trim().isNotEmpty) {
          await destFile.writeAsString(converted, flush: true);
          return destLrcPath;
        }
      }
    } catch (e) {
      debugPrint('[UnifiedAudioImport] attach companion subtitle failed: $e');
    }
    return null;
  }

  /// Sao lưu danh sách `(sourcePath, displayName)` vào `audio_imports/`.
  Future<List<ImportedAudioEntry>> persistPickedFiles(
    List<({String path, String name})> files,
  ) async {
    final imported = <ImportedAudioEntry>[];
    for (final file in files) {
      try {
        final res = await _audioImport.ensurePersistent(
          sourcePath: file.path,
          displayName: file.name,
        );
        final companionLrc = await _attachCompanionSidecarIfPresent(
          sourceAudioPath: file.path,
          persistentAudioPath: res.path,
        );
        final cleanTitle = file.name.trim().isNotEmpty
            ? p.basenameWithoutExtension(file.name.trim())
            : p.basenameWithoutExtension(res.displayName);
        imported.add(
          ImportedAudioEntry(
            persistentPath: res.path,
            displayName: cleanTitle.isEmpty ? res.displayName : cleanTitle,
            companionLrcPath: companionLrc,
          ),
        );
      } catch (e) {
        debugPrint('[UnifiedAudioImport] Bỏ qua ${file.name}: $e');
      }
    }
    return imported;
  }

  /// Mở trình chọn tệp âm thanh (mặc định cho phép chọn 1 hoặc nhiều bài cùng
  /// lúc), sao lưu bền vững và phát ngay (1 bài → `loadSong`, nhiều bài →
  /// `startQueue`).
  Future<bool> pickAndPlayAudio(
    BuildContext context, {
    bool allowMultiple = true,
    ValueChanged<bool>? onImportingChanged,
    VoidCallback? onSingleTrackLoaded,
    Future<void> Function()? onCompleted,
  }) async {
    FilePickerResult? result;
    try {
      result = await FilePicker.pickFiles(
        type: FileType.audio,
        allowMultiple: allowMultiple,
      );
    } catch (e) {
      debugPrint('[UnifiedAudioImport] FilePicker error: $e');
      return false;
    }

    if (result == null) return false;
    final valid = result.files
        .where((f) => f.path != null && f.path!.trim().isNotEmpty)
        .map((f) => (path: f.path!, name: f.name))
        .toList(growable: false);
    if (valid.isEmpty || !context.mounted) return false;

    onImportingChanged?.call(true);
    List<ImportedAudioEntry> entries = const [];
    try {
      entries = await persistPickedFiles(valid);
    } finally {
      onImportingChanged?.call(false);
    }

    if (!context.mounted) return false;
    if (entries.isEmpty) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            context.uiText(
              'Không lưu được file audio vào thư viện — vui lòng thử lại.',
            ),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return false;
    }

    final player = context.read<PlayerProvider>();
    if (entries.length == 1) {
      final single = entries.first;
      final loaded = await player.loadSong(
        path: single.persistentPath,
        title: single.displayName,
        autoPlay: true,
      );
      if (!context.mounted) return loaded;
      if (!loaded) {
        showPlaybackProblemSnack(
          context,
          player.lastLoadError,
          path: single.persistentPath,
        );
        return false;
      }
      onSingleTrackLoaded?.call();
      await onCompleted?.call();
      return true;
    }

    final loaded = await player.startQueue(
      entries
          .map(
            (e) => AudioQueueItem(
              source: e.persistentPath,
              title: e.displayName,
            ),
          )
          .toList(growable: false),
      skipFailures: true,
    );
    if (!context.mounted) return loaded;
    if (!loaded) {
      showPlaybackProblemSnack(
        context,
        player.lastLoadError,
        path: entries.first.persistentPath,
      );
      return false;
    }
    await onCompleted?.call();
    return true;
  }
}
