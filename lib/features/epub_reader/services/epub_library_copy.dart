// lib/features/epub_reader/services/epub_library_copy.dart
//
// READER-EPUB-001 — Chép EPUB vào bộ nhớ bền của ứng dụng.
//
// Tệp gốc chỉ được đọc. Bản sao không bao giờ ghi đè một cuốn khác trùng tên, và
// nhập lại đúng cuốn cũ thì dùng lại bản đã có thay vì nhân đôi dung lượng.
// Hai lượt nhập chạy đồng thời cũng không ghi đè lẫn nhau: tệp tạm là riêng
// cho từng lượt và đích được chốt nguyên tử (`_claimTarget`). Giới hạn còn
// lại: nếu tiến trình giữ chỗ chết, hoặc bị treo quá 5 giây, đúng giữa
// create(exclusive) và rename, lượt nhập sau chờ quá hạn rồi đi tiếp tên kế
// tiếp — tối đa trùng một bản trong cửa sổ đó, không mất hay trộn dữ liệu,
// và đích trống không bao giờ bị xóa nhầm (xem `_waitForClaimToSettle`).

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
  // Hai seam dưới đây chỉ dành cho test (ép dừng giữa chừng để tái hiện race
  // thật); caller production không truyền, hành vi mặc định không đổi.
  Future<void> Function(File source, File part)? partCopierForTest,
  Future<void> Function(File target)? onClaimCreatedForTest,
  Future<void> Function(File target)? onFreeCandidateForTest,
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
      // Mỗi ứng viên thử tối đa vài lượt: đích có thể biến mất trong lúc chờ
      // (lượt giữ chỗ lỗi và dọn đích trống của mình) thì thử chốt lại cùng
      // tên; hết lượt thử vẫn tiến sang ứng viên kế để đảm bảo vòng lặp chạy.
      for (var attempt = 0; attempt < 3; attempt++) {
        if (await target.exists()) {
          // Phân biệt đích đã có nội dung với đích trống đang được lượt khác
          // chốt (placeholder 0 byte giữa create và rename): chờ cho lượt giữ
          // chỗ hoàn tất rồi mới kết luận trùng/khác cuốn.
          if (await _quietLength(target) == 0) {
            await _waitForClaimToSettle(target);
          }
          if (await target.exists()) {
            if (await _isSameBook(target, book, loader)) return target.path;
            break; // Khác cuốn: sang ứng viên kế tiếp.
          }
          continue; // Biến mất trong lúc chờ: thử lại cùng tên.
        }
        await onFreeCandidateForTest?.call(target);
        // Chỉ chép vào tệp tạm khi thật sự cần một đích mới. Tệp tạm là riêng
        // cho lượt nhập này (xem _writeUniquePartCopy): hai lượt đồng thời
        // không bao giờ dùng chung một file tạm.
        part ??= await _writeUniquePartCopy(
          source,
          folder,
          stem,
          copier: partCopierForTest ?? _copyWholeFile,
        );
        if (await _claimTarget(
          part,
          target,
          beforeRename: onClaimCreatedForTest,
        )) {
          return target.path;
        }
        // Thua O_EXCL: đích vừa xuất hiện có thể là placeholder 0 byte của
        // lượt thắng chưa rename xong (đi qua nhánh exists==false cùng lúc).
        // Áp đúng quy tắc chờ/so sánh như đầu vòng lặp, không so vân tay ngay
        // với đích trống rồi vội sang tên kế.
        if (await target.exists() && await _quietLength(target) == 0) {
          await _waitForClaimToSettle(target);
        }
        if (await target.exists()) {
          if (await _isSameBook(target, book, loader)) return target.path;
          break; // Khác cuốn: sang ứng viên kế tiếp.
        }
        // Biến mất trong lúc chờ: thử lại cùng tên ở lượt kế.
      }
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

Future<int> _quietLength(File file) async {
  try {
    return await file.length();
  } on FileSystemException {
    return -1;
  }
}

/// Chờ một đích 0 byte đang được lượt khác chốt: đích thật chỉ trống trong
/// khoảng giữa `create(exclusive: true)` và `rename`, rất ngắn với một tiến
/// trình còn sống. Quá hạn (5 giây) mà vẫn 0 byte thì coi như giữ chỗ bị bỏ
/// lại: caller đi tiếp ứng viên kế tiếp, KHÔNG xóa đích đó — không phân biệt
/// chắc chắn được giữa tiến trình đã chết và tiến trình còn sống nhưng bị
/// treo quá cửa sổ chờ, và xóa nhầm sẽ phá lượt đang chốt dở. Trong cả hai
/// trường hợp đó kết quả tối đa là một bản trùng ở tên kế tiếp, không mất dữ
/// liệu; cửa sổ này tuy rất hẹp nhưng không tuyên bố loại trừ tuyệt đối.
Future<void> _waitForClaimToSettle(File target) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (DateTime.now().isBefore(deadline)) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    if (!await target.exists()) return;
    if (await _quietLength(target) > 0) return;
  }
}

Future<bool> _isSameBook(File file, EpubBook book, EpubLoader loader) async {
  if (await _quietLength(file) != book.fileLength) return false;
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
  String stem, {
  required Future<void> Function(File source, File part) copier,
}) async {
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
    try {
      await copier(source, part);
    } on FileSystemException {
      // Dọn NGAY tệp tạm của lượt này: caller chưa kịp gán `part` nếu chép
      // lỗi giữa chừng, nên finally ngoài không thấy file để dọn. Chỉ xóa
      // file do lượt này sở hữu — không đụng tệp tạm/đích của lượt khác.
      await _deleteQuietly(part);
      rethrow;
    }
    return part;
  }
  throw FileSystemException(
    'Không tạo được tệp tạm duy nhất trong ${folder.path}',
  );
}

Future<void> _copyWholeFile(File source, File part) async {
  await source.copy(part.path);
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
Future<bool> _claimTarget(
  File part,
  File target, {
  Future<void> Function(File target)? beforeRename,
}) async {
  try {
    await target.create(exclusive: true);
  } on PathExistsException {
    return false;
  }
  try {
    await beforeRename?.call(target);
    await part.rename(target.path);
    return true;
  } catch (_) {
    // Rename (hoặc seam test) lỗi giữa chừng: đích trống là của lượt này —
    // dọn đi để tên này không bị một file 0 byte giữ chỗ vĩnh viễn, rồi báo
    // lỗi gốc lên trên.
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
