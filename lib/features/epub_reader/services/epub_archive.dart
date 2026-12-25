// lib/features/epub_reader/services/epub_archive.dart
//
// READER-EPUB-001 — Đọc ZIP của EPUB một cách phòng thủ.
//
// Vì sao không dùng `ZipDecoder` của `package:archive`: nó nạp cả gói vào RAM và
// tin kích thước khai báo. EPUB là tệp người dùng nhận từ nơi khác, nên ở đây:
//   * chỉ đọc Central Directory, rồi đọc TỪNG mục khi cần (tệp lớn không phình
//     RAM);
//   * KHÔNG ghi mục nào ra đĩa, và vẫn từ chối cả gói nếu có tên thoát thư mục;
//   * đếm byte THẬT lúc giải nén, dừng ngay khi vượt trần (bom ZIP).

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../epub_models.dart';

/// Trần an toàn của trình đọc EPUB.
class EpubLimits {
  const EpubLimits._();

  /// Kích thước tệp `.epub`.
  static const int maxFileBytes = 300 * 1024 * 1024;

  /// Số mục trong gói.
  static const int maxEntries = 10000;

  /// Kích thước Central Directory.
  static const int maxDirectoryBytes = 16 * 1024 * 1024;

  /// Tổng kích thước sau giải nén mà gói tự khai.
  static const int maxDeclaredBytes = 1024 * 1024 * 1024;

  /// Tệp điều khiển (container, OPF, mục lục, encryption).
  static const int maxPackageBytes = 8 * 1024 * 1024;

  /// Một chương XHTML.
  static const int maxChapterBytes = 12 * 1024 * 1024;

  /// Một ảnh (đã giải nén khỏi ZIP, chưa giải mã điểm ảnh).
  static const int maxImageBytes = 24 * 1024 * 1024;

  /// Số điểm ảnh tối đa sẽ giải mã.
  static const int maxImagePixels = 40 * 1000 * 1000;

  /// Độ lồng thẻ tối đa.
  static const int maxMarkupDepth = 512;
}

class EpubArchive {
  const EpubArchive._({
    required this.path,
    required this.length,
    required this.fingerprint,
    required this.entries,
  });

  /// Dựng lại từ [EpubBook] đã mở, không đọc lại Central Directory.
  factory EpubArchive.ofBook(EpubBook book) => EpubArchive._(
        path: book.filePath,
        length: book.fileLength,
        fingerprint: book.fingerprint,
        entries: book.entries,
      );

  final String path;
  final int length;
  final String fingerprint;
  final Map<String, EpubZipEntry> entries;

  static const int _eocdSize = 22;
  static const int _eocdSignature = 0x06054b50;
  static const int _centralSignature = 0x02014b50;
  static const int _localSignature = 0x04034b50;

  /// Mở và kiểm tra chỉ mục của gói. Đồng bộ: gọi trong isolate nền.
  static EpubArchive openSync(String path) {
    switch (FileSystemEntity.typeSync(path)) {
      case FileSystemEntityType.notFound:
        throw const EpubException(EpubIssue.missing);
      case FileSystemEntityType.file:
        break;
      default:
        throw const EpubException(EpubIssue.unreadable);
    }

    return _withFile(path, (raf) {
      final length = raf.lengthSync();
      if (length == 0) throw const EpubException(EpubIssue.empty);
      if (length > EpubLimits.maxFileBytes) {
        throw const EpubException(EpubIssue.tooLarge);
      }
      final head = _readAt(raf, 0, math.min(4, length));
      if (head.length < 4 || _u32(head, 0) != _localSignature) {
        throw const EpubException(EpubIssue.notEpub);
      }

      final (offset, size, count) = _findDirectory(raf, length);
      final directory = _readAt(raf, offset, size);
      if (directory.length != size) {
        throw const EpubException(EpubIssue.corrupt);
      }
      return EpubArchive._(
        path: path,
        length: length,
        fingerprint: sha256
            .convert(utf8.encode('${sha256.convert(directory)}:$length'))
            .toString()
            .substring(0, 32),
        entries: _parseDirectory(directory, count, offset),
      );
    });
  }

  bool has(String name) => entries.containsKey(name);

  /// Đọc trọn một mục, tối đa [maxBytes] byte SAU giải nén.
  Uint8List readSync(String name, {required int maxBytes}) {
    final entry = entries[name];
    if (entry == null) throw const EpubException(EpubIssue.corrupt);
    if (entry.uncompressedSize > maxBytes) {
      throw const EpubException(EpubIssue.tooLarge);
    }

    return _withFile(path, (raf) {
      final header = _readAt(raf, entry.localHeaderOffset, 30);
      if (header.length != 30 || _u32(header, 0) != _localSignature) {
        throw const EpubException(EpubIssue.corrupt);
      }
      final start =
          entry.localHeaderOffset + 30 + _u16(header, 26) + _u16(header, 28);
      if (start + entry.compressedSize > raf.lengthSync()) {
        throw const EpubException(EpubIssue.corrupt);
      }

      final output = _BoundedSink(maxBytes);
      raf.setPositionSync(start);
      if (entry.method == 0) {
        _copy(raf, entry.compressedSize, output.add);
      } else if (entry.method == 8) {
        try {
          final inflater =
              ZLibDecoder(raw: true).startChunkedConversion(output);
          _copy(raf, entry.compressedSize, inflater.add);
          inflater.close();
        } on EpubException {
          rethrow;
        } on Exception {
          throw const EpubException(EpubIssue.corrupt);
        }
      } else {
        throw const EpubException(EpubIssue.corrupt);
      }

      final bytes = output.takeBytes();
      if (bytes.length != entry.uncompressedSize) {
        throw const EpubException(EpubIssue.corrupt);
      }
      return bytes;
    });
  }

  static T _withFile<T>(String path, T Function(RandomAccessFile raf) body) {
    RandomAccessFile? raf;
    try {
      raf = File(path).openSync();
      return body(raf);
    } on FileSystemException {
      throw const EpubException(EpubIssue.unreadable);
    } finally {
      raf?.closeSync();
    }
  }

  static void _copy(
    RandomAccessFile raf,
    int count,
    void Function(List<int> chunk) emit,
  ) {
    var left = count;
    while (left > 0) {
      final chunk = raf.readSync(math.min(left, 64 * 1024));
      if (chunk.isEmpty) throw const EpubException(EpubIssue.corrupt);
      left -= chunk.length;
      emit(chunk);
    }
  }

  static Uint8List _readAt(RandomAccessFile raf, int offset, int count) {
    raf.setPositionSync(offset);
    return raf.readSync(count);
  }

  /// Trả về (vị trí, kích thước, số mục) của Central Directory.
  static (int, int, int) _findDirectory(RandomAccessFile raf, int length) {
    final tailSize = math.min(length, _eocdSize + 0xFFFF);
    final tail = _readAt(raf, length - tailSize, tailSize);
    for (var i = tail.length - _eocdSize; i >= 0; i--) {
      if (_u32(tail, i) != _eocdSignature) continue;
      if (i + _eocdSize + _u16(tail, i + 20) > tail.length) continue;

      final count = _u16(tail, i + 10);
      final size = _u32(tail, i + 12);
      final offset = _u32(tail, i + 16);
      // Gói nhiều đĩa hoặc Zip64: EPUB dưới trần kích thước không cần tới.
      if (_u16(tail, i + 4) != 0 || _u16(tail, i + 8) != count) break;
      if (count == 0xFFFF || size == 0xFFFFFFFF || offset == 0xFFFFFFFF) break;
      if (offset + size > length - tailSize + i) break;
      if (count > EpubLimits.maxEntries ||
          size > EpubLimits.maxDirectoryBytes) {
        throw const EpubException(EpubIssue.tooLarge);
      }
      return (offset, size, count);
    }
    throw const EpubException(EpubIssue.corrupt);
  }

  static Map<String, EpubZipEntry> _parseDirectory(
    Uint8List bytes,
    int count,
    int directoryOffset,
  ) {
    final entries = <String, EpubZipEntry>{};
    var declared = 0;
    var i = 0;
    for (var n = 0; n < count; n++) {
      if (i + 46 > bytes.length || _u32(bytes, i) != _centralSignature) {
        throw const EpubException(EpubIssue.corrupt);
      }
      final flags = _u16(bytes, i + 8);
      final compressed = _u32(bytes, i + 20);
      final uncompressed = _u32(bytes, i + 24);
      final nameLength = _u16(bytes, i + 28);
      final next =
          i + 46 + nameLength + _u16(bytes, i + 30) + _u16(bytes, i + 32);
      if (next > bytes.length) throw const EpubException(EpubIssue.corrupt);

      final madeByUnix = bytes[i + 5] == 3;
      final unixMode = _u32(bytes, i + 38) >> 16;
      if (madeByUnix && (unixMode & 0xF000) == 0xA000) {
        throw const EpubException(EpubIssue.unsafePath);
      }

      final rawName = _decodeName(bytes.sublist(i + 46, i + 46 + nameLength));
      final name = normalizeEntryName(rawName);
      if (name == null) throw const EpubException(EpubIssue.unsafePath);
      if ((flags & 0x1) != 0) {
        throw const EpubException(EpubIssue.drmProtected);
      }

      declared += uncompressed;
      if (declared > EpubLimits.maxDeclaredBytes) {
        throw const EpubException(EpubIssue.tooLarge);
      }
      final offset = _u32(bytes, i + 42);
      if (offset + compressed > directoryOffset) {
        throw const EpubException(EpubIssue.corrupt);
      }

      final isDirectory = rawName.endsWith('/') || rawName.endsWith(r'\');
      if (!isDirectory && name.isNotEmpty) {
        entries[name] = EpubZipEntry(
          name: name,
          method: _u16(bytes, i + 10),
          compressedSize: compressed,
          uncompressedSize: uncompressed,
          localHeaderOffset: offset,
        );
      }
      i = next;
    }
    return entries;
  }

  /// Chuẩn hoá tên mục; null khi tên có thể trỏ ra ngoài gói.
  static String? normalizeEntryName(String raw) {
    if (raw.isEmpty || raw.contains('\u0000')) return null;
    final unified = raw.replaceAll(r'\', '/');
    if (unified.startsWith('/') || RegExp(r'^[A-Za-z]:').hasMatch(unified)) {
      return null;
    }
    final segments = <String>[];
    for (final segment in unified.split('/')) {
      if (segment.isEmpty || segment == '.') continue;
      if (segment == '..') return null;
      segments.add(segment);
    }
    return segments.join('/');
  }

  static String _decodeName(List<int> bytes) {
    try {
      return utf8.decode(bytes);
    } on FormatException {
      return latin1.decode(bytes);
    }
  }

  static int _u16(Uint8List b, int i) => b[i] | (b[i + 1] << 8);

  static int _u32(Uint8List b, int i) =>
      b[i] | (b[i + 1] << 8) | (b[i + 2] << 16) | (b[i + 3] << 24);
}

/// Gom byte giải nén và dừng ngay khi vượt trần.
class _BoundedSink implements Sink<List<int>> {
  _BoundedSink(this.maxBytes);

  final int maxBytes;
  final BytesBuilder _builder = BytesBuilder();

  @override
  void add(List<int> chunk) {
    if (_builder.length + chunk.length > maxBytes) {
      throw const EpubException(EpubIssue.tooLarge);
    }
    _builder.add(chunk);
  }

  @override
  void close() {}

  Uint8List takeBytes() => _builder.takeBytes();
}
