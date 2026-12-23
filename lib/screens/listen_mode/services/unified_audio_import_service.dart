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
//
// LISTEN-MULTI-FILE-001 (THƯ-38) — bổ sung chế độ NỐI VÀO HÀNG ĐỢI:
//   - Khi đã có bài đang phát / hàng đợi hiện hữu, các tệp được chọn được
//     thêm vào CUỐI hàng đợi theo đúng thứ tự picker trả về, KHÔNG dừng bài,
//     KHÔNG xoá hàng đợi cũ, KHÔNG tải/gửi âm thanh ra ngoài.
//   - Khi chưa có bài nào, phát bài đầu tiên và xếp các bài còn lại theo thứ tự
//     (giữ nguyên luồng cũ).
//   - Picker theo tệp (`FilePicker.pickFiles`, `allowMultiple: true`) — không
//     xin quyền đọc toàn bộ thư viện; cache của file_picker được copy vào
//     `audio_imports/` theo quy tắc dedup hiện có của `AudioImportService`.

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

/// Một tệp do picker trả về: đường dẫn + tên hiển thị.
typedef PickedAudioFile = ({String path, String name});

/// Bộ chọn tệp có thể thay thế trong test (không cần platform channel).
typedef PickAudioFilesFn = Future<List<PickedAudioFile>?> Function({
  required bool allowMultiple,
});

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

/// Kết quả một lần nhập: danh sách tệp lưu được + số tệp bỏ qua (mất quyền,
/// hỏng, hệ thống dọn cache trước khi copy...).
class UnifiedAudioImportOutcome {
  const UnifiedAudioImportOutcome({
    required this.entries,
    required this.skippedCount,
  });

  final List<ImportedAudioEntry> entries;
  final int skippedCount;
}

/// Thông báo đã thêm N bài (và M tệp bỏ qua nếu có) — một SnackBar duy nhất,
/// từng phần đi qua `context.uiText` để đủ 8 locale.
void showAudioQueueAddedSnack(
  BuildContext context, {
  required int added,
  int skipped = 0,
}) {
  if (added <= 0 && skipped <= 0) return;
  final spans = <InlineSpan>[];
  if (added > 0) {
    spans.add(
      TextSpan(
        text: context.uiText('Đã thêm $added bài vào danh sách phát'),
      ),
    );
  }
  if (skipped > 0) {
    if (spans.isNotEmpty) spans.add(const TextSpan(text: ' · '));
    spans.add(
      TextSpan(
        text: context.uiText('Bỏ qua $skipped tệp không đọc được'),
      ),
    );
  }
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
    SnackBar(
      // `Text` shim của localized_material.dart không có `Text.rich` ⇒ dùng
      // `RichText` trực tiếp (vẫn đi qua `context.uiText` từng phần).
      content: RichText(text: TextSpan(children: spans)),
      behavior: SnackBarBehavior.floating,
    ),
  );
}

class UnifiedAudioImportService {
  UnifiedAudioImportService({
    AudioImportService? audioImportService,
    PickAudioFilesFn? pickFiles,
  })  : _audioImport = audioImportService ?? AudioImportService.instance,
        _pickFiles = pickFiles ?? pickFilesWithFilePicker;

  static final UnifiedAudioImportService instance =
      UnifiedAudioImportService();

  final AudioImportService _audioImport;
  final PickAudioFilesFn _pickFiles;

  /// Picker theo tệp thật — không yêu cầu quyền toàn bộ thư viện.
  /// Trả `null` khi người dùng hủy hoặc picker lỗi; giữ nguyên thứ tự trả về.
  static Future<List<PickedAudioFile>?> pickFilesWithFilePicker({
    required bool allowMultiple,
  }) async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.audio,
        allowMultiple: allowMultiple,
      );
      if (result == null) return null; // người dùng hủy
      return result.files
          .where((f) => f.path != null && f.path!.trim().isNotEmpty)
          .map((f) => (path: f.path!, name: f.name))
          .toList(growable: false);
    } catch (e) {
      debugPrint('[UnifiedAudioImport] FilePicker error: $e');
      return null;
    }
  }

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

  /// Sao lưu danh sách `(sourcePath, displayName)` vào `audio_imports/`,
  /// giữ thứ tự đầu vào và đếm tệp lỗi (không dừng cả lô vì 1 tệp hỏng).
  Future<UnifiedAudioImportOutcome> importPickedFiles(
    List<PickedAudioFile> files,
  ) async {
    final imported = <ImportedAudioEntry>[];
    var skipped = 0;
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
        skipped++;
        debugPrint('[UnifiedAudioImport] Bỏ qua ${file.name}: $e');
      }
    }
    return UnifiedAudioImportOutcome(entries: imported, skippedCount: skipped);
  }

  /// Giữ tương thích với caller cũ chỉ cần danh sách tệp đã lưu.
  Future<List<ImportedAudioEntry>> persistPickedFiles(
    List<PickedAudioFile> files,
  ) async =>
      (await importPickedFiles(files)).entries;

  /// Mở trình chọn tệp âm thanh, sao lưu bền vững và đưa vào hàng đợi.
  ///
  /// [allowMultiple] mặc định `true` — chọn nhiều tệp trong một lần.
  ///
  /// [preserveQueue] (mặc định `true`, LISTEN-MULTI-FILE-001):
  ///   - Đã có bài đang phát / hàng đợi: nối các tệp mới vào CUỐI hàng đợi
  ///     theo thứ tự chọn qua `PlayerProvider.enqueue`, không dừng bài, không
  ///     xoá hàng đợi, không đổi repeat mode.
  ///   - Chưa có bài nào: phát bài đầu tiên, các bài còn lại nối sau
  ///     (`loadSong` cho 1 bài / `startQueue` cho nhiều bài).
  /// Truyền `false` để giữ hành vi cũ «thay thế hàng đợi và phát ngay».
  ///
  /// Trả `true` khi có ít nhất một bài được thêm/phát; `false` khi hủy, lỗi
  /// picker hoặc không lưu được tệp nào.
  Future<bool> pickAndPlayAudio(
    BuildContext context, {
    bool allowMultiple = true,
    bool preserveQueue = true,
    ValueChanged<bool>? onImportingChanged,
    VoidCallback? onSingleTrackLoaded,
    Future<void> Function()? onCompleted,
  }) async {
    final valid = await _pickFiles(allowMultiple: allowMultiple);
    if (valid == null || valid.isEmpty || !context.mounted) return false;

    onImportingChanged?.call(true);
    UnifiedAudioImportOutcome outcome;
    try {
      outcome = await importPickedFiles(valid);
    } finally {
      onImportingChanged?.call(false);
    }

    if (!context.mounted) return false;
    final entries = outcome.entries;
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
    final items = entries
        .map(
          (e) => AudioQueueItem(
            source: e.persistentPath,
            title: e.displayName,
          ),
        )
        .toList(growable: false);
    final hasActivePlayback =
        player.currentSongPath != null || player.queueItems.isNotEmpty;

    if (preserveQueue && hasActivePlayback) {
      // Không chạm engine: currentSongPath, trạng thái phát, activeIndex,
      // failedIndices và repeatMode đều giữ nguyên.
      final added = player.enqueue(items);
      if (!context.mounted) return added > 0;
      showAudioQueueAddedSnack(
        context,
        added: added,
        skipped: outcome.skippedCount,
      );
      await onCompleted?.call();
      return added > 0;
    }

    // Chưa có bài đang phát (hoặc caller yêu cầu thay thế hàng đợi).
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
      showAudioQueueAddedSnack(
        context,
        added: 1,
        skipped: outcome.skippedCount,
      );
      onSingleTrackLoaded?.call();
      await onCompleted?.call();
      return true;
    }

    final loaded = await player.startQueue(
      items,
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
    showAudioQueueAddedSnack(
      context,
      added: items.length,
      skipped: outcome.skippedCount,
    );
    await onCompleted?.call();
    return true;
  }
}
