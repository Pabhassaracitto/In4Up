import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'ocr_study_store.dart';

/// Conservative application limits; the native scanner is never asked to hold
/// an unbounded document. The plugin forwards pageLimit to Google Play services.
class OcrScanLimits {
  OcrScanLimits._();

  static const maxDocumentPages = 50;
  static const standardRoundPages = 20;
  static const lowMemoryRoundPages = 10;
  static const lowMemoryBytes = 3 * 1024 * 1024 * 1024;

  static int roundPages(int? totalRamBytes, int remaining) {
    if (remaining <= 0) return 0;
    final limit = totalRamBytes == null || totalRamBytes < lowMemoryBytes
        ? lowMemoryRoundPages
        : standardRoundPages;
    return remaining < limit ? remaining : limit;
  }
}

enum OcrScanBatchError { pageLimit, storageLimit, missingImage, duplicateImage }

class OcrScanBatchException implements Exception {
  const OcrScanBatchException(this.kind, {this.page});

  final OcrScanBatchError kind;
  final int? page;

  @override
  String toString() => 'OcrScanBatchException($kind, page: $page)';
}

/// Owns only copies under an app-private directory. The scanner's originals are
/// never deleted or modified. A batch is published only when every file has
/// been copied; earlier batches remain usable if a later one fails.
class OcrScanSession {
  OcrScanSession({
    Future<Directory> Function()? temporary,
    this.maxPages = OcrScanLimits.maxDocumentPages,
    this.maxImageBytes = OcrStudyStore.maxImageBytes,
  }) : _temporary = temporary ?? getTemporaryDirectory;

  final Future<Directory> Function() _temporary;
  final int maxPages;
  final int maxImageBytes;
  final List<String> _paths = [];
  final Set<String> _sources = {};
  Directory? _directory;
  int _bytes = 0;
  int _batch = 0;
  Completer<void>? _copying;
  Future<void>? _disposeFuture;
  String? _firstSource;
  bool _disposed = false;

  List<String> get paths => List.unmodifiable(_paths);
  String? get firstSource => _firstSource;
  int get remaining => maxPages - _paths.length;
  int get bytes => _bytes;

  Future<void> add(List<String> sources) async {
    if (_disposed) throw StateError('OCR scan session is closed');
    if (_copying != null) {
      throw StateError('An OCR scan batch is already being copied');
    }
    if (sources.isEmpty) return;
    if (sources.length > remaining) {
      throw const OcrScanBatchException(OcrScanBatchError.pageLimit);
    }
    final copying = _copying = Completer<void>();
    Directory? staging;
    var published = false;
    try {
      final seen = <String>{};
      var total = _bytes;
      for (var i = 0; i < sources.length; i++) {
        final path = sources[i];
        if (path.trim().isEmpty) {
          throw OcrScanBatchException(
            OcrScanBatchError.missingImage,
            page: i + 1,
          );
        }
        final file = File(path);
        if (!await file.exists()) {
          throw OcrScanBatchException(
            OcrScanBatchError.missingImage,
            page: i + 1,
          );
        }
        String key;
        int size;
        try {
          key = p.normalize(await file.resolveSymbolicLinks());
          size = await file.length();
        } on FileSystemException {
          if (!await file.exists()) {
            throw OcrScanBatchException(
              OcrScanBatchError.missingImage,
              page: i + 1,
            );
          }
          rethrow;
        }
        if (!seen.add(key) || _sources.contains(key)) {
          throw OcrScanBatchException(
            OcrScanBatchError.duplicateImage,
            page: i + 1,
          );
        }
        if (size <= 0) {
          throw OcrScanBatchException(
            OcrScanBatchError.missingImage,
            page: i + 1,
          );
        }
        total += size;
        if (total > maxImageBytes) {
          throw OcrScanBatchException(
            OcrScanBatchError.storageLimit,
            page: i + 1,
          );
        }
      }

      _directory ??= await (await _temporary()).createTemp('ocr-scan-');
      staging = await _directory!.createTemp('.batch-');
      final owned = <String>[];
      var copiedBytes = _bytes;
      for (var i = 0; i < sources.length; i++) {
        final extension = p.extension(sources[i]).toLowerCase();
        final suffix =
            const {'.jpg', '.jpeg', '.png', '.webp'}.contains(extension)
            ? extension
            : '.jpg';
        final target = p.join(staging.path, 'page-${i + 1}$suffix');
        final source = File(sources[i]);
        try {
          await source.copy(target);
        } on FileSystemException {
          if (!await source.exists()) {
            throw OcrScanBatchException(
              OcrScanBatchError.missingImage,
              page: i + 1,
            );
          }
          rethrow;
        }
        final size = await File(target).length();
        if (size <= 0) {
          throw OcrScanBatchException(
            OcrScanBatchError.missingImage,
            page: i + 1,
          );
        }
        copiedBytes += size;
        if (copiedBytes > maxImageBytes) {
          throw OcrScanBatchException(
            OcrScanBatchError.storageLimit,
            page: i + 1,
          );
        }
        owned.add(target);
      }
      final destination = Directory(p.join(_directory!.path, 'batch-$_batch'));
      await staging.rename(destination.path);
      staging = null;
      _paths.addAll([
        for (var i = 0; i < owned.length; i++)
          p.join(destination.path, p.basename(owned[i])),
      ]);
      _firstSource ??= sources.first;
      _sources.addAll(seen);
      _bytes = copiedBytes;
      _batch++;
      published = true;
    } finally {
      if (!published && staging != null && await staging.exists()) {
        await staging.delete(recursive: true);
      }
      _copying = null;
      copying.complete();
    }
  }

  Future<void> dispose() => _disposeFuture ??= _dispose();

  Future<void> _dispose() async {
    _disposed = true;
    if (_copying != null) await _copying!.future;
    final directory = _directory;
    if (directory != null && await directory.exists()) {
      await directory.delete(recursive: true);
    }
  }
}
