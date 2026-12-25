// lib/core/files/zip_safety_guard.dart
//
// WORD-READ-EXPORT-001 · THƯ-42 — HUB (25/12) yêu cầu: trần kích thước phải
// được kiểm **trước hoặc trong khi** giải nén, không phải sau khi đã cấp phát.
//
// Vì sao cần tệp này (lỗ hổng cụ thể đã bị bắt):
//   * `ZipDecoder().decodeBytes(bytes)` và `ZLibDecoder(...).convert(...)` của
//     đường đọc `.docx` giải nén TRƯỚC, rồi mới so `codeUnits.length`. Một tệp
//     80 MiB nén cực cao có thể phình thành hàng GiB ⇒ trần "kiểm sau" không
//     cứu được bộ nhớ (OOM/kill app trên Android).
//
// Cách làm: **đọc Central Directory** (bảng mục lục của ZIP, nằm thô trong tệp)
// để biết số mục, kích thước nén và kích thước khai báo của từng mục — tất cả
// KHÔNG cần giải nén một byte nào. Chỉ khi bảng này nằm trong trần mới cho phép
// giải nén, và lúc giải nén vẫn có trần cứng (xem `cappedInflate`).
//
// Giới hạn của cách này (ghi rõ để không tuyên bố quá):
//   * Kích thước khai báo có thể bị GIẢ MẠO. Vì vậy sau khi giải nén, nơi gọi
//     vẫn phải so độ dài thật với trần (defense in depth) — nhưng lỗi giả mạo
//     "nhỏ" chỉ làm tệp bị từ chối, không làm phình bộ nhớ, vì bộ giải nén
//     luôn chạy qua `cappedInflate` (trần cứng, cắt giữa dòng).
//   * ZIP64 (kích thước > 4 GiB) không được hỗ trợ: báo `unverified` để nơi gọi
//     quyết định (tệp `.docx` thật > 4 GiB nằm ngoài phạm vi app).
//   * Không có Central Directory (ZIP "streaming" hiếm) → `unverified`.

import 'dart:convert';
import 'dart:io' show ZLibDecoder;
import 'dart:typed_data';

/// Trần an toàn cho một gói ZIP. Đơn vị: byte.
class ZipSafetyLimits {
  const ZipSafetyLimits({
    this.maxFileBytes = 80 * 1024 * 1024,
    this.maxEntries = 20000,
    this.maxPartUncompressedBytes = 64 * 1024 * 1024,
    this.maxTotalUncompressedBytes = 128 * 1024 * 1024,
    this.maxEntryRatio = 200,
    this.maxTotalRatio = 100,
  });

  /// Trần kích thước tệp trên đĩa (đã nén).
  final int maxFileBytes;

  /// Trần số mục trong gói.
  final int maxEntries;

  /// Trần kích thước giải nén của MỘT mục.
  final int maxPartUncompressedBytes;

  /// Trần tổng kích thước giải nén của mọi mục.
  final int maxTotalUncompressedBytes;

  /// Trần tỉ lệ nén của một mục (`uncompressed / compressed`). Tệp Word thật
  /// thường 5–20×; 200× đã là rất rộng. Bom ZIP thường 1000× trở lên.
  final int maxEntryRatio;

  /// Trần tỉ lệ nén của cả gói.
  final int maxTotalRatio;
}

/// Kết luận của một lần soi gói.
enum ZipSafetyVerdict {
  /// Trong mọi trần — được phép giải nén.
  ok,

  /// Vượt trần kích thước/số mục (kể cả bom nén) — phải từ chối.
  tooLarge,

  /// Tỉ lệ nén bất thường dù kích thước khai báo còn nhỏ — phải từ chối.
  suspiciousRatio,

  /// Bảng mục lục hỏng/không đọc được — coi như tệp hỏng.
  malformed,

  /// Không đọc được bảng mục lục (ZIP64 / ZIP streaming) — nơi gọi tự quyết;
  /// bộ giải nén vẫn bị chặn bởi trần cứng khi chạy.
  unverified,
}

/// Kết quả soi — đủ số liệu để log/kiểm chứng, không chỉ một cờ đúng/sai.
class ZipSafetyReport {
  const ZipSafetyReport({
    required this.verdict,
    this.entries = 0,
    this.totalCompressed = 0,
    this.totalUncompressed = 0,
    this.largestEntry = '',
    this.detail = '',
  });

  final ZipSafetyVerdict verdict;
  final int entries;
  final int totalCompressed;
  final int totalUncompressed;
  final String largestEntry;
  final String detail;

  bool get canInflate =>
      verdict == ZipSafetyVerdict.ok || verdict == ZipSafetyVerdict.unverified;

  @override
  String toString() => 'ZipSafetyReport(${verdict.name}, entries=$entries, '
      'compressed=$totalCompressed, uncompressed=$totalUncompressed, '
      'largest=$largestEntry, detail=$detail)';
}

/// Soi gói ZIP **trước khi giải nén**.
class ZipSafetyGuard {
  const ZipSafetyGuard._();

  static const int _eocdSignature = 0x06054b50; // PK\x05\x06
  static const int _cdSignature = 0x02014b50; // PK\x01\x02
  static const int _zip64Sentinel = 0xFFFFFFFF;
  static const int _eocdMinSize = 22;

  /// Quét Central Directory của [bytes] và trả kết luận.
  ///
  /// Hàm này KHÔNG giải nén, không cấp phát theo kích thước khai báo — chỉ đọc
  /// các trường số nguyên trong tệp.
  static ZipSafetyReport inspect(
    List<int> bytes, {
    ZipSafetyLimits limits = const ZipSafetyLimits(),
  }) {
    if (bytes.length > limits.maxFileBytes) {
      return ZipSafetyReport(
        verdict: ZipSafetyVerdict.tooLarge,
        detail: 'tệp ${bytes.length} B > trần ${limits.maxFileBytes} B',
      );
    }

    final eocd = _findEocd(bytes);
    if (eocd < 0) {
      return const ZipSafetyReport(
        verdict: ZipSafetyVerdict.unverified,
        detail: 'không thấy End of Central Directory',
      );
    }

    final declaredEntries = _u16(bytes, eocd + 10);
    final cdSize = _u32(bytes, eocd + 12);
    final cdOffset = _u32(bytes, eocd + 16);

    if (declaredEntries == _zip64Sentinel ||
        cdSize == _zip64Sentinel ||
        cdOffset == _zip64Sentinel) {
      return const ZipSafetyReport(
        verdict: ZipSafetyVerdict.unverified,
        detail: 'ZIP64 (không hỗ trợ)',
      );
    }
    if (declaredEntries > limits.maxEntries) {
      return ZipSafetyReport(
        verdict: ZipSafetyVerdict.tooLarge,
        entries: declaredEntries,
        detail: '$declaredEntries mục > trần ${limits.maxEntries}',
      );
    }
    if (cdOffset <= 0 || cdSize <= 0 || cdOffset + cdSize > bytes.length) {
      return const ZipSafetyReport(
        verdict: ZipSafetyVerdict.malformed,
        detail: 'Central Directory nằm ngoài tệp',
      );
    }

    var pos = cdOffset;
    final cdEnd = cdOffset + cdSize;
    var entries = 0;
    var totalCompressed = 0;
    var totalUncompressed = 0;
    var largestName = '';
    var largestSize = 0;

    while (pos + 46 <= cdEnd) {
      if (_u32(bytes, pos) != _cdSignature) {
        return ZipSafetyReport(
          verdict: ZipSafetyVerdict.malformed,
          entries: entries,
          detail: 'mục lục hỏng tại offset $pos',
        );
      }
      final compSize = _u32(bytes, pos + 20);
      final uncompSize = _u32(bytes, pos + 24);
      final nameLen = _u16(bytes, pos + 28);
      final extraLen = _u16(bytes, pos + 30);
      final commentLen = _u16(bytes, pos + 32);
      final nameStart = pos + 46;
      final next = nameStart + nameLen + extraLen + commentLen;
      if (nameStart + nameLen > cdEnd || next > cdEnd) {
        return ZipSafetyReport(
          verdict: ZipSafetyVerdict.malformed,
          entries: entries,
          detail: 'mục lục vượt quá vùng khai báo',
        );
      }
      if (compSize == _zip64Sentinel || uncompSize == _zip64Sentinel) {
        return ZipSafetyReport(
          verdict: ZipSafetyVerdict.unverified,
          entries: entries,
          detail: 'mục ZIP64 (không hỗ trợ)',
        );
      }

      final name = utf8.decode(
        Uint8List.fromList(bytes.sublist(nameStart, nameStart + nameLen)),
        allowMalformed: true,
      );

      entries++;
      if (entries > limits.maxEntries) {
        return ZipSafetyReport(
          verdict: ZipSafetyVerdict.tooLarge,
          entries: entries,
          detail: 'vượt trần số mục ${limits.maxEntries}',
        );
      }

      // Kích thước KHAI BÁO — kiểm ngay, chưa giải nén byte nào.
      if (uncompSize > limits.maxPartUncompressedBytes) {
        return ZipSafetyReport(
          verdict: ZipSafetyVerdict.tooLarge,
          entries: entries,
          totalCompressed: totalCompressed,
          totalUncompressed: totalUncompressed,
          largestEntry: name,
          detail: '$name khai báo $uncompSize B '
              '> trần mỗi phần ${limits.maxPartUncompressedBytes} B',
        );
      }
      if (compSize > 0 &&
          uncompSize > compSize * limits.maxEntryRatio &&
          uncompSize - compSize * limits.maxEntryRatio > 4096) {
        return ZipSafetyReport(
          verdict: ZipSafetyVerdict.suspiciousRatio,
          entries: entries,
          totalCompressed: totalCompressed,
          totalUncompressed: totalUncompressed,
          largestEntry: name,
          detail: '$name tỉ lệ nén ${uncompSize ~/ compSize}× '
              '> trần ${limits.maxEntryRatio}×',
        );
      }

      totalCompressed += compSize;
      totalUncompressed += uncompSize;
      if (uncompSize > largestSize) {
        largestSize = uncompSize;
        largestName = name;
      }
      if (totalUncompressed > limits.maxTotalUncompressedBytes) {
        return ZipSafetyReport(
          verdict: ZipSafetyVerdict.tooLarge,
          entries: entries,
          totalCompressed: totalCompressed,
          totalUncompressed: totalUncompressed,
          largestEntry: largestName,
          detail: 'tổng giải nén $totalUncompressed B '
              '> trần ${limits.maxTotalUncompressedBytes} B',
        );
      }

      pos = next;
    }

    if (totalCompressed > 0 &&
        totalUncompressed > totalCompressed * limits.maxTotalRatio &&
        totalUncompressed - totalCompressed * limits.maxTotalRatio > 65536) {
      return ZipSafetyReport(
        verdict: ZipSafetyVerdict.suspiciousRatio,
        entries: entries,
        totalCompressed: totalCompressed,
        totalUncompressed: totalUncompressed,
        largestEntry: largestName,
        detail: 'tỉ lệ nén cả gói ${totalUncompressed ~/ totalCompressed}× '
            '> trần ${limits.maxTotalRatio}×',
      );
    }

    return ZipSafetyReport(
      verdict: ZipSafetyVerdict.ok,
      entries: entries,
      totalCompressed: totalCompressed,
      totalUncompressed: totalUncompressed,
      largestEntry: largestName,
    );
  }

  /// Giải nén DEFLATE (raw, có fallback zlib) với **trần cứng**: chạm trần là
  /// dừng ngay giữa dòng, không giữ thêm byte nào. Trả `null` nếu vượt trần,
  /// sai định dạng hoặc lỗi giải nén.
  ///
  /// Đây là lớp chặn **trong khi** giải nén — lớp duy nhất còn tác dụng khi
  /// kích thước khai báo trong Central Directory bị giả mạo.
  static Uint8List? cappedInflate(
    List<int> data, {
    int maxBytes = 64 * 1024 * 1024,
    bool raw = true,
  }) {
    final sink = _CappedByteSink(maxBytes);
    try {
      final conversion = _decoder(raw: raw).startChunkedConversion(sink);
      conversion.add(data);
      conversion.close();
      return sink.takeBytes();
    } on _InflateTooLarge {
      return null;
    } catch (_) {
      // Một số công cụ bọc zlib (RFC 1950) thay vì raw deflate.
      if (raw) {
        final retry = _CappedByteSink(maxBytes);
        try {
          final conversion = _decoder(raw: false).startChunkedConversion(retry);
          conversion.add(data);
          conversion.close();
          return retry.takeBytes();
        } on _InflateTooLarge {
          return null;
        } catch (_) {
          return null;
        }
      }
      return null;
    }
  }

  static ZLibDecoder _decoder({required bool raw}) => ZLibDecoder(raw: raw);

  /// Tìm offset của End of Central Directory (quét ngược từ cuối tệp).
  static int _findEocd(List<int> bytes) {
    final minStart = bytes.length - (_eocdMinSize + 0xFFFF);
    final start = minStart < 0 ? 0 : minStart;
    for (var i = bytes.length - _eocdMinSize; i >= start; i--) {
      if (bytes[i] == 0x50 &&
          bytes[i + 1] == 0x4B &&
          bytes[i + 2] == 0x05 &&
          bytes[i + 3] == 0x06) {
        return i;
      }
    }
    return -1;
  }

  static int _u16(List<int> b, int i) => b[i] | (b[i + 1] << 8);

  static int _u32(List<int> b, int i) =>
      b[i] | (b[i + 1] << 8) | (b[i + 2] << 16) | (b[i + 3] << 24);
}

/// Sink giữ tối đa [maxBytes]; vượt là ném để bộ giải nén dừng ngay.
class _CappedByteSink implements Sink<List<int>> {
  _CappedByteSink(this.maxBytes);

  final int maxBytes;
  final List<int> _chunks = <int>[];
  int _length = 0;

  @override
  void add(List<int> data) {
    _length += data.length;
    if (_length > maxBytes) throw const _InflateTooLarge();
    _chunks.addAll(data);
  }

  @override
  void close() {}

  Uint8List takeBytes() => Uint8List.fromList(_chunks);
}

class _InflateTooLarge implements Exception {
  const _InflateTooLarge();
}
