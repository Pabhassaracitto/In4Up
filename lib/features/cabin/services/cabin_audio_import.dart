import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../models/cabin_session.dart';
import 'cabin_session_store.dart';

/// A source segment whose timestamps refer to the original WAV file.
class CabinImportSegment {
  const CabinImportSegment({required this.start, required this.end, required this.text});
  final Duration start;
  final Duration end;
  final String text;
}

class CabinImportResult {
  const CabinImportResult(this.session, this.untranslatedCount);
  final CabinSession session;
  final int untranslatedCount;
}

class CabinImportCancelled implements Exception {
  const CabinImportCancelled();
}

/// Cancellation belongs to this import. A registered file session can stop
/// queued/chunked STT, but an already-running native operation may finish first.
class CabinImportCancellation {
  bool _cancelled = false;
  void Function()? _listener;

  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    _listener?.call();
  }

  void setListener(void Function()? listener) {
    _listener = listener;
    if (_cancelled && listener != null) listener();
  }

  void check() {
    if (_cancelled) throw const CabinImportCancelled();
  }
}

typedef CabinFileTranscriber = Future<List<CabinImportSegment>> Function(
    String path, String language);
typedef CabinTextTranslator = Future<String?> Function(
    String text, String sourceLang, String targetLang);

/// A marked, unpublished import left behind by a previous app termination.
class CabinIncompleteImport {
  const CabinIncompleteImport(this.path, this.bytes);
  final String path;
  final int bytes;
}

/// Creates an unsaved Cabin session from a user-selected PCM WAV. Audio is
/// copied only when explicitly requested. No incomplete session is published.
class CabinAudioImport {
  CabinAudioImport({required this.transcribe, required this.translate,
      CabinSessionStore? store}) : _store = store ?? CabinSessionStore.instance;

  static const maxBytes = 512 * 1024 * 1024;
  static const _markerName = '.cabin-import-incomplete';
  static const _markerContent = 'cabin-import-v1';
  static final Set<String> _activeImports = {};

  /// Only explicitly marked, uncommitted imports may be offered for cleanup.
  /// Never infer ownership from a filename alone or touch published sessions.
  static Future<List<CabinIncompleteImport>> incompleteImports({CabinSessionStore? store}) async {
    final root = await (store ?? CabinSessionStore.instance).rootDir();
    final result = <CabinIncompleteImport>[];
    await for (final item in root.list(followLinks: false)) {
      if (item is! Directory || _activeImports.contains(item.path)) continue;
      if (!await _isIncomplete(item)) continue;
      var size = 0;
      await for (final child in item.list(followLinks: false)) {
        if (child is File) {
          final stat = await child.stat();
          if (stat.type == FileSystemEntityType.file) size += stat.size;
        }
      }
      result.add(CabinIncompleteImport(item.path, size));
    }
    return result;
  }

  static Future<bool> _isIncomplete(Directory dir) async {
    if (_activeImports.contains(dir.path)) return false;
    try {
      if (!dir.uri.pathSegments.where((part) => part.isNotEmpty).last.startsWith('import-')) {
        return false;
      }
      if (await FileSystemEntity.type(dir.path, followLinks: false) !=
          FileSystemEntityType.directory) return false;
      final marker = File('${dir.path}/$_markerName');
      if (await FileSystemEntity.type(marker.path, followLinks: false) !=
          FileSystemEntityType.file) return false;
      if ((await marker.stat()).size != _markerContent.length ||
          await marker.readAsString() != _markerContent) return false;
      return await FileSystemEntity.type('${dir.path}/session.json', followLinks: false) ==
          FileSystemEntityType.notFound;
    } on FileSystemException {
      return false;
    }
  }

  /// Revalidate identity and state after confirmation; no automatic deletion.
  static Future<bool> discardIncomplete(CabinIncompleteImport item,
      {CabinSessionStore? store}) async {
    final root = await (store ?? CabinSessionStore.instance).rootDir();
    // Match a direct child from a fresh listing; do not trust an arbitrary path.
    await for (final child in root.list(followLinks: false)) {
      if (child is! Directory || child.path != item.path) continue;
      if (!await _isIncomplete(child) || _activeImports.contains(child.path)) return false;
      await child.delete(recursive: true);
      return true;
    }
    return false;
  }
  final CabinFileTranscriber transcribe;
  final CabinTextTranslator translate;
  final CabinSessionStore _store;

  Future<CabinImportResult> run({
    required String path,
    required String sourceLang,
    required String targetLang,
    required bool keepAudio,
    required CabinImportCancellation cancellation,
    void Function(int done, int total)? onProgress,
  }) async {
    if (sourceLang.trim().isEmpty || targetLang.trim().isEmpty) {
      throw const FormatException('Languages are required');
    }
    final file = File(path);
    final duration = await _wavDuration(file);
    cancellation.check();
    final originalDigest = await sha256.bind(file.openRead()).first;
    cancellation.check();
    final segments = await transcribe(path, sourceLang);
    cancellation.check();
    if (segments.isEmpty) throw const FormatException('No transcript segments');
    // Validate every nonempty segment before translating any text or publishing
    // files. Never attach an out-of-file end to an otherwise valid transcript.
    var previousStart = Duration.zero;
    for (final segment in segments) {
      if (segment.text.trim().isEmpty) continue;
      if (segment.start.isNegative || segment.start < previousStart ||
          segment.start >= duration || segment.end < segment.start || segment.end > duration) {
        throw const FormatException('Invalid transcript timestamps');
      }
      previousStart = segment.start;
    }
    final entries = <CabinTranscriptEntry>[];
    var missing = 0;
    for (var i = 0; i < segments.length; i++) {
      cancellation.check();
      final segment = segments[i];
      final text = segment.text.trim();
      if (text.isEmpty) continue;
      String? translated;
      try {
        translated = await translate(text, sourceLang, targetLang);
      } catch (_) {
        translated = null;
      }
      cancellation.check();
      if (translated == null || translated.trim().isEmpty) missing++;
      entries.add(CabinTranscriptEntry(
        id: 'import_$i', offset: segment.start, sourceText: text,
        endOffset: segment.end > segment.start ? segment.end : null,
        translatedText: translated?.trim() ?? '',
        sourceLang: sourceLang, targetLang: targetLang,
      ));
      onProgress?.call(i + 1, segments.length);
    }
    if (entries.isEmpty) throw const FormatException('No transcript text');
    if (await sha256.bind(file.openRead()).first != originalDigest) {
      throw const FileSystemException('Source changed during import');
    }
    cancellation.check();

    final root = await _store.rootDir();
    final dir = await root.createTemp('import-');
    _activeImports.add(dir.path);
    final id = dir.uri.pathSegments.where((s) => s.isNotEmpty).last;
    final session = CabinSession(
      id: id, dirPath: dir.path, title: 'Cabin ${sourceLang.toUpperCase()} → ${targetLang.toUpperCase()}',
      createdAt: DateTime.now(), duration: duration,
      sourceLang: sourceLang, targetLang: targetLang, engine: 'file',
      status: CabinSessionStatus.unsaved, hasAudio: keepAudio,
      entryCount: entries.length,
    );
    try {
      await File('${dir.path}/$_markerName').writeAsString(_markerContent, flush: true);
      cancellation.check();
      if (keepAudio) {
        final output = File(session.audioPath).openWrite();
        try {
          await for (final chunk in file.openRead()) {
            cancellation.check();
            output.add(chunk);
          }
          await output.flush();
        } finally {
          await output.close();
        }
        if (await sha256.bind(File(session.audioPath).openRead()).first != originalDigest) {
          throw const FileSystemException('Copied audio differs from source');
        }
      }
      cancellation.check();
      await File(session.journalPath).writeAsString(
          '${entries.map((e) => jsonEncode(e.toJson())).join('\n')}\n', flush: true);
      await _store.writeTranscripts(session, entries, session.textMode);
      cancellation.check();
      // Commit marker last: list() only exposes directories with metadata.
      await _store.writeMeta(session);
      cancellation.check();
      try {
        await File('${dir.path}/$_markerName').delete();
      } catch (_) {
        // A committed session is never considered incomplete even if the
        // marker could not be removed.
      }
      return CabinImportResult(session, missing);
    } catch (_) {
      if (await dir.exists()) await dir.delete(recursive: true);
      rethrow;
    } finally {
      _activeImports.remove(dir.path);
    }
  }

  /// The desktop Whisper backend expects 16 kHz mono WAV. Its converter
  /// currently passes all WAV files through unchanged, so reject other WAV
  /// formats rather than silently misrecognizing or failing in native code.
  static Future<Duration> _wavDuration(File file) async {
    final size = await file.length();
    if (size < 44 || size > maxBytes) throw const FormatException('Invalid WAV size');
    final input = await file.open();
    try {
      final header = await input.read(12);
      if (ascii.decode(header.sublist(0, 4), allowInvalid: true) != 'RIFF' ||
          ascii.decode(header.sublist(8, 12), allowInvalid: true) != 'WAVE') {
        throw const FormatException('Not a WAV file');
      }
      final declaredSize = ByteData.sublistView(Uint8List.fromList(header))
          .getUint32(4, Endian.little) + 8;
      if (declaredSize != size) throw const FormatException('Invalid RIFF size');
      var pos = 12;
      var chunks = 0;
      int? bytesPerSecond;
      int? blockAlign;
      int? audioBytes;
      while (pos + 8 <= declaredSize) {
        if (++chunks > 4096) throw const FormatException('Too many WAV chunks');
        await input.setPosition(pos);
        final chunk = await input.read(8);
        final name = ascii.decode(chunk.sublist(0, 4), allowInvalid: true);
        final length = ByteData.sublistView(Uint8List.fromList(chunk)).getUint32(4, Endian.little);
        final start = pos + 8;
        if (length + (length.isOdd ? 1 : 0) > declaredSize - start) {
          throw const FormatException('Truncated WAV chunk');
        }
        if (name == 'fmt ') {
          if (length < 16 || bytesPerSecond != null) {
            throw const FormatException('Invalid WAV format chunk');
          }
          final fmt = ByteData.sublistView(Uint8List.fromList(await input.read(16)));
          final format = fmt.getUint16(0, Endian.little);
          final channels = fmt.getUint16(2, Endian.little);
          final sampleRate = fmt.getUint32(4, Endian.little);
          final byteRate = fmt.getUint32(8, Endian.little);
          final align = fmt.getUint16(12, Endian.little);
          final bits = fmt.getUint16(14, Endian.little);
          if (format != 1 || bits != 16 || channels != 1 || sampleRate != 16000 ||
              align != channels * 2 || byteRate != sampleRate * align) {
            throw const FormatException('Unsupported WAV format');
          }
          bytesPerSecond = byteRate;
          blockAlign = align;
        } else if (name == 'data') {
          if (audioBytes != null) throw const FormatException('Multiple WAV data chunks');
          audioBytes = length;
        }
        pos = start + length + (length.isOdd ? 1 : 0);
      }
      if (pos != declaredSize || bytesPerSecond == null || blockAlign == null ||
          audioBytes == null || audioBytes == 0 || audioBytes % blockAlign != 0) {
        throw const FormatException('WAV data missing');
      }
      final duration = Duration(microseconds: audioBytes * 1000000 ~/ bytesPerSecond);
      // The desktop backend may load the entire file into native memory.
      if (duration > const Duration(hours: 1)) {
        throw const FormatException('WAV exceeds one hour');
      }
      return duration;
    } finally {
      await input.close();
    }
  }
}
