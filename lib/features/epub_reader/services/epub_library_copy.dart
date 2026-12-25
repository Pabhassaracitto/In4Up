// lib/features/epub_reader/services/epub_library_copy.dart
//
// READER-EPUB-001 — Chép EPUB vào bộ nhớ bền của ứng dụng.
//
// Tệp gốc chỉ được đọc. Bản sao không bao giờ ghi đè một cuốn khác trùng tên, và
// nhập lại đúng cuốn cũ thì dùng lại bản đã có thay vì nhân đôi dung lượng.

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../../core/files/export_destination.dart';
import '../epub_models.dart';
import 'epub_loader.dart';

const String kEpubStorageFolder = 'in4up_epubs';

Future<String> copyEpubIntoLibrary({
  required EpubBook book,
  required Directory documentsDir,
  required EpubLoader loader,
  String? preferredName,
}) async {
  try {
    final folder = Directory(p.join(documentsDir.path, kEpubStorageFolder));
    final source = File(book.filePath);
    if (p.isWithin(
      p.normalize(folder.absolute.path),
      p.normalize(source.absolute.path),
    )) {
      return source.path;
    }
    await folder.create(recursive: true);

    final name = epubLibraryFileName(preferredName ?? p.basename(source.path));
    final stem = p.basenameWithoutExtension(name);
    for (var n = 1; n < 1000; n++) {
      final target = File(
        p.join(folder.path, n == 1 ? name : '$stem ($n).epub'),
      );
      if (!await target.exists()) {
        await _copyAtomically(source, target);
        return target.path;
      }
      if (await _isSameBook(target, book, loader)) return target.path;
    }
  } on FileSystemException {
    throw const EpubException(EpubIssue.storageFailed);
  }
  throw const EpubException(EpubIssue.storageFailed);
}

/// Tên tệp an toàn, luôn đuôi `.epub`, không quá giới hạn 255 byte của hệ tệp.
String epubLibraryFileName(String raw) {
  final safe = ExportDestinationPolicy.sanitizeFileName(
    raw,
    fallbackStem: 'book',
  );
  var stem = p.extension(safe).toLowerCase() == '.epub'
      ? p.basenameWithoutExtension(safe)
      : safe;
  while (utf8.encode(stem).length > 200) {
    stem = String.fromCharCodes(stem.runes.take(stem.runes.length - 1));
  }
  stem = stem.trim();
  return '${stem.isEmpty ? 'book' : stem}.epub';
}

Future<bool> _isSameBook(File file, EpubBook book, EpubLoader loader) async {
  if (await file.length() != book.fileLength) return false;
  try {
    return (await loader.open(file.path)).fingerprint == book.fingerprint;
  } on EpubException {
    return false;
  }
}

Future<void> _copyAtomically(File source, File target) async {
  final part = File('${target.path}.part');
  try {
    await source.copy(part.path);
    await part.rename(target.path);
  } on FileSystemException {
    if (await part.exists()) await part.delete();
    rethrow;
  }
}
