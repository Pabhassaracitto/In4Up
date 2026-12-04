import 'dart:io';

/// Exact, process-local ownership of STT scratch outputs, never filename guesses.
/// Each operation receives an OS-allocated private directory. Cleanup only
/// accepts paths allocated by this owner, including after a failed write.
/// Crash or isolate death may leave OS-managed temp files; this is not a sweep.
class OwnedSttScratch {
  OwnedSttScratch({Directory? root}) : _root = root ?? Directory.systemTemp;
  final Directory _root;
  final Map<String, Directory> _owned = {};

  Future<String> produce(String fileName,
      Future<void> Function(String outputPath) write) async {
    if (fileName.isEmpty || fileName == '.' || fileName == '..' ||
        fileName.contains(RegExp(r'[/\\]'))) {
      throw ArgumentError.value(fileName, 'fileName', 'A basename is required');
    }
    final directory = await _root.createTemp('in4up_stt_');
    final output = '${directory.path}/$fileName';
    _owned[output] = directory;
    try {
      await write(output);
      if (!await File(output).exists()) {
        throw const FileSystemException('STT scratch output was not created');
      }
      return output;
    } catch (_) {
      // Preserve the original conversion error. Retain ownership on cleanup
      // failure so a caller holding the output path can explicitly retry.
      try { await cleanup(output); } catch (_) {}
      rethrow;
    }
  }

  Future<void> cleanup(String outputPath) async {
    final directory = _owned[outputPath];
    if (directory == null) return;
    if (await directory.exists()) await directory.delete(recursive: true);
    _owned.remove(outputPath);
  }
}
