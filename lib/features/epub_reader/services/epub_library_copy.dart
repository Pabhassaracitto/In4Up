// lib/features/epub_reader/services/epub_library_copy.dart
//
// READER-EPUB-001 — Chép EPUB vào bộ nhớ bền của ứng dụng.
//
// Tệp gốc chỉ được đọc. Bản sao không bao giờ ghi đè một cuốn khác trùng tên, và
// nhập lại đúng cuốn cũ thì dùng lại bản đã có thay vì nhân đôi dung lượng.
// Hai lượt nhập chạy đồng thời cũng không ghi đè lẫn nhau: tệp tạm là riêng
// cho từng lượt và đích được chốt nguyên tử (`_claimTarget`).

import 'dart:convert';
import 'dart:io';
import 'dart:math';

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
  File? part;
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
      if (await target.exists()) {
        if (await _isSameBook(target, book, loader)) return target.path;
        continue;
      }
      // Chỉ chép vào tệp tạm khi thật sự cần một đích mới. Tệp tạm là riêng
      // cho lượt nhập này (xem _writeUniquePartCopy): hai lượt đồng thời
      // không bao giờ dùng chung một file tạm.
      part ??= await _writeUniquePartCopy(source, folder, stem);
      if (await _claimTarget(part, target)) return target.path;
      // Đích bị lượt nhập khác chiếm đúng lúc ta kiểm tra: đó có thể là cùng
      // cuốn sách (nhập đồng thời) thì dùng lại, không nhân đôi.
      if (await _isSameBook(target, book, loader)) return target.path;
    }
  } on FileSystemException {
    throw const EpubException(EpubIssue.storageFailed);
  } finally {
    await _deleteQuietly(part);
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
  } on FileSystemException {
    // Đích biến mất giữa lúc kiểm tra (lượt khác dọn dở dang): coi như khác
    // cuốn để vòng lặp đi tiếp sang ứng viên kế, không làm hỏng lượt nhập.
    return false;
  }
}

/// Chép nguồn vào một tệp tạm RIÊNG cho lượt nhập này, nằm ngay trong thư mục
/// đích (cùng hệ tệp để rename không lỗi khác ổ). Tên gồm pid, bộ
/// đếm trong tiến trình, mốc thời gian và số ngẫu nhiên bảo mật — hai lượt
/// nhập (kể cả khác tiến trình) không thể trùng tên.
Future<File> _writeUniquePartCopy(
  File source,
  Directory folder,
  String stem,
) async {
  for (var attempt = 0; attempt < 20; attempt++) {
    final part = File(
      p.join(
        folder.path,
        '.$stem.part-$pid-${_nextPartSeq()}-'
        '${DateTime.now().microsecondsSinceEpoch}-'
        '${Random.secure().nextInt(1 << 32).toRadixString(16)}.tmp',
      ),
    );
    if (await part.exists()) continue;
    await source.copy(part.path);
    return part;
  }
  throw FileSystemException(
    'Không tạo được tệp tạm duy nhất trong ${folder.path}',
  );
}

int _partSeq = 0;

int _nextPartSeq() => ++_partSeq;

/// Chốt [target] cho [part] theo cách nguyên tử, không bao giờ ghi đè một
/// cuốn sách đã lưu, kể cả khi nhiều lượt nhập (tiến trình/isolate khác)
/// đang chạy cùng lúc. Trả false khi đích đã thuộc về người khác.
///
/// Cơ chế là `create(exclusive: true)` — tức `open(2)` với `O_EXCL` trên
/// POSIX, nguyên tử ở cấp hệ tệp: đúng một lượt được cấp tên đích, không tồn
/// tại "kiểm tra rồi ghi" như `exists()` trước đây. Lượt thắng được một đích
/// trống của chính mình rồi `rename` tệp tạm hoàn chỉnh đè lên nó; lượt thua
/// `PathExistsException`. Không dùng `Link.create`: trên POSIX đó là
/// symbolic link, và sau khi dọn tệp tạm đích sẽ thành liên kết treo.
Future<bool> _claimTarget(File part, File target) async {
  try {
    await target.create(exclusive: true);
  } on PathExistsException {
    return false;
  }
  try {
    await part.rename(target.path);
    return true;
  } catch (_) {
    // Rename lỗi giữa chừng: đích trống là của lượt này — dọn đi để tên này
    // không bị một file 0 byte giữ chỗ vĩnh viễn, rồi báo lỗi gốc lên trên.
    await _deleteQuietly(target);
    rethrow;
  }
}

Future<void> _deleteQuietly(File? file) async {
  if (file == null) return;
  try {
    if (await file.exists()) await file.delete();
  } on FileSystemException {
    // Dọn dẹp là nỗ lực tốt nhất: lỗi ở đây không được biến thành lỗi nhập
    // sách đã thành công, và không được che mất lỗi gốc.
  }
}
