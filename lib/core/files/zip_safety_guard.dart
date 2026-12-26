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
// HUB rà 26/12 (đúng): soi bảng mục lục vẫn CHƯA đủ nếu nơi đọc vẫn gọi
// `archive`. Đã đọc mã nguồn `archive` 4.7.1 (bản đang pin trong pubspec.lock)
// để trả lời chính xác thay vì đoán:
//   * `ZipDecoder.decodeBytes` KHÔNG giải nén eager — `ArchiveFile` chỉ giữ
//     `_rawContent`, giải nén khi đọc `.content` (`ArchiveFile.readBytes`).
//   * Nhưng khi giải nén, trần của nó **là con số khai báo**
//     (`_outputLimit => uncompressedSize`, `maxOutputSize` của ZLibDecoder), tức
//     vẫn tin metadata — đúng thứ HUB nói có thể bị giả nhỏ.
//   * `decodeBytes` mặc định `verify: false, throwOnError: false` ⇒
//     `guardDecode` **nuốt** `ArchiveException` và trả về nội dung RỖNG: hỏng
//     âm thầm, không fail-closed.
//   * Đường `.content` còn cấp phát đệm trước `zipDecodeBufferSize(...)` tới
//     `min(khai báo, nén×1032, 500 MB)`.
// ⇒ Không dùng `ArchiveFile.content` cho `.docx` nữa. `ZipCappedReader` (dưới)
// đọc thẳng Central Directory, tự cắt theo trần CỦA MÌNH trong khi inflate,
// đối chiếu độ dài thật với khai báo và fail-closed khi không kiểm được.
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

  /// Giải nén DEFLATE với **trần cứng**, trả cả số byte đã sinh ra.
  ///
  /// `producedBytes` là bằng chứng định lượng cho "không cấp phát quá trần":
  /// sink chỉ giữ tối đa [maxBytes], chạm trần là ném ngay giữa dòng.
  static CappedInflateResult cappedInflateChecked(
    List<int> data, {
    int maxBytes = 64 * 1024 * 1024,
    bool raw = true,
  }) {
    var out = _inflateCapped(data, maxBytes, raw: raw);
    // Một số công cụ bọc zlib (RFC 1950) thay vì raw deflate: chỉ thử lại khi
    // lần đầu hỏng vì lý do định dạng, KHÔNG thử lại khi đã chạm trần.
    if (out.bytes == null && !out.exceeded && raw) {
      out = _inflateCapped(data, maxBytes, raw: false);
    }
    return out;
  }

  /// Như [cappedInflateChecked] nhưng chỉ trả byte (giữ API cũ cho nơi khác).
  static Uint8List? cappedInflate(
    List<int> data, {
    int maxBytes = 64 * 1024 * 1024,
    bool raw = true,
  }) =>
      cappedInflateChecked(data, maxBytes: maxBytes, raw: raw).bytes;

  static CappedInflateResult _inflateCapped(
    List<int> data,
    int maxBytes, {
    required bool raw,
  }) {
    final sink = _CappedByteSink(maxBytes);
    try {
      final conversion = _decoder(raw: raw).startChunkedConversion(sink);
      conversion.add(data);
      conversion.close();
      // Có đầu vào mà không sinh ra byte nào ⇒ dữ liệu nén vô nghĩa. Không
      // được coi là "thành công với nội dung rỗng" (fail-closed).
      if (data.isNotEmpty && sink.produced == 0) {
        return const CappedInflateResult(
          bytes: null,
          producedBytes: 0,
          exceeded: false,
        );
      }
      return CappedInflateResult(
        bytes: sink.takeBytes(),
        producedBytes: sink.produced,
        exceeded: false,
      );
    } on _InflateTooLarge {
      return CappedInflateResult(
        bytes: null,
        producedBytes: sink.produced,
        exceeded: true,
      );
    } catch (_) {
      return CappedInflateResult(
        bytes: null,
        producedBytes: sink.produced,
        exceeded: false,
      );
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

/// Kết quả một lần giải nén có trần.
class CappedInflateResult {
  const CappedInflateResult({
    required this.bytes,
    required this.producedBytes,
    required this.exceeded,
  });

  /// `null` khi chạm trần hoặc dữ liệu nén hỏng.
  final Uint8List? bytes;

  /// Số byte bộ giải nén đã sinh ra (kể cả phần bị cắt) — dùng cho test/bằng
  /// chứng "không cấp phát quá trần".
  final int producedBytes;

  /// `true` nếu bị cắt vì vượt trần.
  final bool exceeded;

  bool get isOk => bytes != null && !exceeded;
}

/// Sink giữ tối đa [maxBytes]; vượt là ném để bộ giải nén dừng ngay.
class _CappedByteSink implements Sink<List<int>> {
  _CappedByteSink(this.maxBytes);

  final int maxBytes;
  final List<int> _chunks = <int>[];

  /// Tổng số byte đã nhận từ bộ giải nén, kể cả phần vượt trần.
  int produced = 0;

  @override
  void add(List<int> data) {
    produced += data.length;
    if (produced > maxBytes) throw const _InflateTooLarge();
    _chunks.addAll(data);
  }

  @override
  void close() {}

  Uint8List takeBytes() => Uint8List.fromList(_chunks);
}

class _InflateTooLarge implements Exception {
  const _InflateTooLarge();
}

// ── Đọc mục ZIP CÓ TRẦN THẬT (HUB 26/12) ───────────────────────
//
// `ZipSafetyGuard.inspect` chỉ soi **khai báo**. Khi metadata bị giả nhỏ
// ("khai 1 KiB, giải nén 8 MiB"), khai báo nằm trong trần nên `inspect` nói
// `ok`. Vì vậy mọi đường đọc nội dung phải đi qua đây: trần được áp **trong
// lúc inflate**, độ dài thật được đối chiếu với khai báo, và mọi trường hợp
// không kiểm được đều **fail-closed** (không trả dữ liệu, không đoán).

/// Một mục trong Central Directory — đủ thông tin để đọc có trần mà không tin
/// kích thước khai báo.
class ZipEntryRef {
  const ZipEntryRef({
    required this.name,
    required this.compressionMethod,
    required this.compressedSize,
    required this.declaredUncompressedSize,
    required this.localHeaderOffset,
    required this.flags,
  });

  final String name;

  /// 0 = stored, 8 = deflate.
  final int compressionMethod;
  final int compressedSize;

  /// Con số KHAI BÁO — chỉ dùng để đối chiếu, không dùng làm trần.
  final int declaredUncompressedSize;
  final int localHeaderOffset;
  final int flags;

  bool get isEncrypted => (flags & 0x1) != 0;

  @override
  String toString() => 'ZipEntryRef($name, method=$compressionMethod, '
      'comp=$compressedSize, declared=$declaredUncompressedSize)';
}

/// Kết luận một lần đọc mục.
enum ZipReadStatus {
  ok,

  /// Không có mục đó trong gói.
  missing,

  /// Vượt trần **trong khi** giải nén (hoặc kích thước khai báo đã vượt trần).
  tooLarge,

  /// Không kiểm được: mã hoá, độ dài thật ≠ khai báo, header hỏng, dữ liệu nén
  /// hỏng. Fail-closed — không trả byte nào.
  corrupt,

  /// Phương thức nén không hỗ trợ (bzip2/lzma/zstd…) — fail-closed.
  unsupported,
}

/// Kết quả đọc một mục.
class ZipReadResult {
  ZipReadResult({
    required this.status,
    Uint8List? bytes,
    this.producedBytes = 0,
    this.declaredBytes = 0,
    this.detail = '',
  }) : bytes = bytes ?? _empty;

  static final Uint8List _empty = Uint8List(0);

  final ZipReadStatus status;

  /// Rỗng trừ khi [status] == ok.
  final Uint8List bytes;

  /// Số byte bộ giải nén đã sinh ra cho mục này (kể cả phần bị cắt ở trần) —
  /// bằng chứng định lượng "không cấp phát quá trần".
  final int producedBytes;
  final int declaredBytes;
  final String detail;

  bool get isOk => status == ZipReadStatus.ok;

  @override
  String toString() =>
      'ZipReadResult(${status.name}, produced=$producedBytes, '
      'declared=$declaredBytes, detail=$detail)';
}

/// Đọc mục ZIP với trần áp **trong** lúc giải nén.
///
/// Không phụ thuộc `archive`/`ArchiveFile.content`: tự đọc Central Directory,
/// tự cắt theo trần, tự đối chiếu khai báo.
class ZipCappedReader {
  ZipCappedReader._(this._bytes, this._entries, this._maxTotalBytes);

  static const int _localHeaderSignature = 0x04034b50;

  final List<int> _bytes;
  final List<ZipEntryRef> _entries;

  /// Trần TÍCH LUỸ cho mọi lần đọc qua đối tượng này.
  final int _maxTotalBytes;
  int _totalProduced = 0;

  /// `null` khi bảng mục lục không đọc được (ZIP64 / streaming / hỏng) — nơi
  /// gọi phải coi là fail-closed hoặc dùng đường dự phòng có trần riêng.
  static ZipCappedReader? open(
    List<int> bytes, {
    ZipSafetyLimits limits = const ZipSafetyLimits(),
  }) {
    if (bytes.length > limits.maxFileBytes) return null;
    final eocd = ZipSafetyGuard._findEocd(bytes);
    if (eocd < 0) return null;

    final declaredEntries = ZipSafetyGuard._u16(bytes, eocd + 10);
    final cdSize = ZipSafetyGuard._u32(bytes, eocd + 12);
    final cdOffset = ZipSafetyGuard._u32(bytes, eocd + 16);
    const sentinel = 0xFFFFFFFF;
    if (declaredEntries == sentinel ||
        cdSize == sentinel ||
        cdOffset == sentinel) {
      return null;
    }
    if (declaredEntries > limits.maxEntries) return null;
    if (cdOffset <= 0 || cdSize <= 0 || cdOffset + cdSize > bytes.length) {
      return null;
    }

    final entries = <ZipEntryRef>[];
    var pos = cdOffset;
    final cdEnd = cdOffset + cdSize;
    while (pos + 46 <= cdEnd) {
      if (ZipSafetyGuard._u32(bytes, pos) != 0x02014b50) return null;
      final flags = ZipSafetyGuard._u16(bytes, pos + 8);
      final method = ZipSafetyGuard._u16(bytes, pos + 10);
      final compSize = ZipSafetyGuard._u32(bytes, pos + 20);
      final uncompSize = ZipSafetyGuard._u32(bytes, pos + 24);
      final nameLen = ZipSafetyGuard._u16(bytes, pos + 28);
      final extraLen = ZipSafetyGuard._u16(bytes, pos + 30);
      final commentLen = ZipSafetyGuard._u16(bytes, pos + 32);
      final localHeaderOffset = ZipSafetyGuard._u32(bytes, pos + 42);
      final nameStart = pos + 46;
      final next = nameStart + nameLen + extraLen + commentLen;
      if (nameStart + nameLen > cdEnd || next > cdEnd) return null;
      if (compSize == sentinel || uncompSize == sentinel) return null;

      entries.add(
        ZipEntryRef(
          name: utf8.decode(
            Uint8List.fromList(bytes.sublist(nameStart, nameStart + nameLen)),
            allowMalformed: true,
          ),
          compressionMethod: method,
          compressedSize: compSize,
          declaredUncompressedSize: uncompSize,
          localHeaderOffset: localHeaderOffset,
          flags: flags,
        ),
      );
      pos = next;
    }
    if (entries.isEmpty) return null;
    return ZipCappedReader._(
      bytes,
      entries,
      limits.maxTotalUncompressedBytes,
    );
  }

  List<ZipEntryRef> get entries => List<ZipEntryRef>.unmodifiable(_entries);

  int get entryCount => _entries.length;

  Iterable<String> get names => _entries.map((e) => e.name);

  /// Đọc mục [name] (không phân biệt hoa/thường) với trần [maxBytes].
  ///
  /// * Trần áp **trong** inflate: chạm là dừng, không giữ thêm byte.
  /// * Trần không bao giờ vượt quá kích thước khai báo: mục khai 1 KiB mà dữ
  ///   liệu 8 MiB thì bị cắt ở ~1 KiB và bị coi là `tooLarge`, nên không thể
  ///   cấp phát theo dữ liệu thật.
  /// * Độ dài thật ≠ khai báo ⇒ `corrupt` (fail-closed).
  ZipReadResult read(String name, {int maxBytes = 64 * 1024 * 1024}) {
    final target = name.toLowerCase();
    ZipEntryRef? entry;
    for (final e in _entries) {
      if (e.name.toLowerCase() == target) {
        entry = e;
        break;
      }
    }
    if (entry == null) {
      return ZipReadResult(
        status: ZipReadStatus.missing,
        detail: 'không có mục $name',
      );
    }
    if (entry.isEncrypted) {
      return ZipReadResult(
        status: ZipReadStatus.corrupt,
        declaredBytes: entry.declaredUncompressedSize,
        detail: 'mục mã hoá: ${entry.name}',
      );
    }
    if (entry.compressionMethod != 0 && entry.compressionMethod != 8) {
      return ZipReadResult(
        status: ZipReadStatus.unsupported,
        declaredBytes: entry.declaredUncompressedSize,
        detail: 'phương thức nén ${entry.compressionMethod}: ${entry.name}',
      );
    }

    final declared = entry.declaredUncompressedSize;
    if (declared > maxBytes) {
      return ZipReadResult(
        status: ZipReadStatus.tooLarge,
        declaredBytes: declared,
        detail: '${entry.name} khai báo $declared B > trần $maxBytes B',
      );
    }

    // ── Local file header → vùng dữ liệu nén ────────────────────
    final off = entry.localHeaderOffset;
    if (off < 0 || off + 30 > _bytes.length) {
      return ZipReadResult(
        status: ZipReadStatus.corrupt,
        detail: 'local header ngoài tệp',
      );
    }
    if (ZipSafetyGuard._u32(_bytes, off) != _localHeaderSignature) {
      return ZipReadResult(
        status: ZipReadStatus.corrupt,
        detail: 'local header sai chữ ký',
      );
    }
    final localNameLen = ZipSafetyGuard._u16(_bytes, off + 26);
    final localExtraLen = ZipSafetyGuard._u16(_bytes, off + 28);
    final dataStart = off + 30 + localNameLen + localExtraLen;

    final compSize = entry.compressedSize;
    if (compSize < 0 || dataStart + compSize > _bytes.length) {
      return ZipReadResult(
        status: ZipReadStatus.corrupt,
        detail: 'vùng dữ liệu nén ngoài tệp',
      );
    }
    if (compSize == 0) {
      if (declared > 0) {
        return ZipReadResult(
          status: ZipReadStatus.corrupt,
          detail: 'khai báo > 0 nhưng không có dữ liệu nén',
        );
      }
      return ZipReadResult(status: ZipReadStatus.ok);
    }

    // Trần hiệu dụng: trần của nơi gọi, và không bao giờ quá khai báo.
    final cap = declared > 0 && declared < maxBytes ? declared : maxBytes;
    final budgetLeft = _maxTotalBytes - _totalProduced;
    if (budgetLeft <= 0) {
      return ZipReadResult(
        status: ZipReadStatus.tooLarge,
        detail: 'vượt trần tổng giải nén của gói',
      );
    }
    final effectiveCap = cap < budgetLeft ? cap : budgetLeft;

    if (entry.compressionMethod == 0) {
      if (compSize > effectiveCap) {
        return ZipReadResult(
          status: ZipReadStatus.tooLarge,
          producedBytes: compSize,
          declaredBytes: declared,
          detail: '${entry.name}: lưu thô $compSize B > trần $effectiveCap B',
        );
      }
      if (declared > 0 && compSize != declared) {
        return ZipReadResult(
          status: ZipReadStatus.corrupt,
          producedBytes: compSize,
          declaredBytes: declared,
          detail: '${entry.name}: lưu thô $compSize B ≠ khai báo $declared B',
        );
      }
      _totalProduced += compSize;
      return ZipReadResult(
        status: ZipReadStatus.ok,
        bytes: Uint8List.fromList(
          _bytes.sublist(dataStart, dataStart + compSize),
        ),
        producedBytes: compSize,
        declaredBytes: declared,
      );
    }

    // ── deflate: giải nén CÓ TRẦN ──────────────────────────────
    final compressed = Uint8List.fromList(
      _bytes.sublist(dataStart, dataStart + compSize),
    );
    final out = ZipSafetyGuard.cappedInflateChecked(
      compressed,
      maxBytes: effectiveCap,
    );
    if (out.exceeded) {
      return ZipReadResult(
        status: ZipReadStatus.tooLarge,
        producedBytes: out.producedBytes,
        declaredBytes: declared,
        detail: '${entry.name}: giải nén vượt trần $effectiveCap B '
            '(khai báo $declared B) — đã dừng giữa dòng',
      );
    }
    final bytes = out.bytes;
    if (bytes == null) {
      return ZipReadResult(
        status: ZipReadStatus.corrupt,
        producedBytes: out.producedBytes,
        declaredBytes: declared,
        detail: '${entry.name}: dữ liệu nén hỏng',
      );
    }
    if (declared > 0 && bytes.length != declared) {
      return ZipReadResult(
        status: ZipReadStatus.corrupt,
        producedBytes: out.producedBytes,
        declaredBytes: declared,
        detail: '${entry.name}: giải nén ${bytes.length} B ≠ khai báo '
            '$declared B (metadata giả mạo?)',
      );
    }
    _totalProduced += bytes.length;
    return ZipReadResult(
      status: ZipReadStatus.ok,
      bytes: bytes,
      producedBytes: out.producedBytes,
      declaredBytes: declared,
    );
  }
}
