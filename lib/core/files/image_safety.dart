// lib/core/files/image_safety.dart
//
// WORD-READ-EXPORT-001 · THƯ-42 — HUB rà 27/12 (đúng): trần 32 MiB của bộ đọc
// ZIP là kích thước **tệp nén**, KHÔNG phải số pixel hay RAM sau khi giải mã.
// Một PNG vài chục KB khai 60000×60000 (3,6 tỉ pixel ≈ 14 GB RAM khi decode)
// vẫn lọt qua trần byte và làm app bị OOM ngay ở `Image.memory`.
//
// Vì vậy phải đọc **kích thước pixel từ header** (IHDR/SOFn/GIF/BMP/WebP) —
// trước khi giao ảnh cho Flutter decode — và chặn theo:
//   * pixel/ảnh      (mặc định 16 triệu pixel ≈ 64 MB nếu decode full)
//   * pixel/tài liệu (mặc định 64 triệu pixel, cộng dồn mọi ảnh)
//   * byte/ảnh       (32 MiB — vẫn giữ, nhưng KHÔNG phải lớp duy nhất)
// Header không đọc được (định dạng lạ/hỏng) ⇒ KHÔNG đoán: loại ảnh
// (fail-closed) và ghi cảnh báo để màn đọc báo cho người dùng.

import 'dart:typed_data';

/// Kích thước pixel đọc từ header ảnh.
class ImagePixelSize {
  const ImagePixelSize(this.width, this.height);

  final int width;
  final int height;

  /// 0 nếu một cạnh không hợp lệ (> 0 mới tính).
  int get pixels => (width <= 0 || height <= 0) ? 0 : width * height;

  /// RAM ước tính khi decode full (4 byte/pixel) — chỉ để log/giải thích.
  int get decodedBytesEstimate => pixels * 4;

  @override
  String toString() => '${width}×$height';
}

/// Trần an toàn cho ảnh nhúng.
class ImageSafetyLimits {
  const ImageSafetyLimits({
    this.maxBytesPerImage = 32 * 1024 * 1024,
    this.maxPixelsPerImage = 16 * 1000 * 1000,
    this.maxDocumentPixels = 64 * 1000 * 1000,
  });

  final int maxBytesPerImage;
  final int maxPixelsPerImage;
  final int maxDocumentPixels;
}

/// Kết luận cho một ảnh.
enum ImageSafetyVerdict {
  ok,

  /// Vượt trần byte của ảnh (bộ đọc ZIP đã cắt inflate ở trần này).
  tooManyBytes,

  /// Số pixel/ảnh vượt trần ⇒ decode sẽ ngốn RAM.
  tooManyPixels,

  /// Cộng dồn pixel của cả tài liệu vượt trần.
  documentBudgetExceeded,

  /// Không đọc được kích thước pixel (định dạng lạ/hỏng) — fail-closed.
  unknownFormat,
}

/// Kết quả một lần kiểm ảnh.
class ImageSafetyReport {
  const ImageSafetyReport({
    required this.verdict,
    this.size,
    this.detail = '',
  });

  final ImageSafetyVerdict verdict;
  final ImagePixelSize? size;
  final String detail;

  bool get isOk => verdict == ImageSafetyVerdict.ok;
  int get pixels => size?.pixels ?? 0;

  @override
  String toString() =>
      'ImageSafetyReport(${verdict.name}, $size, $detail)';
}

/// Đọc kích thước pixel từ header ảnh — không decode, không cấp phát theo ảnh.
class ImageProbe {
  const ImageProbe._();

  /// `null` khi không nhận dạng được hoặc header không hợp lệ.
  static ImagePixelSize? detect(List<int> bytes) {
    if (bytes.length < 16) return null;
    if (_isPng(bytes)) return _pngSize(bytes);
    if (_isJpeg(bytes)) return _jpegSize(bytes);
    if (_isGif(bytes)) return _gifSize(bytes);
    if (_isWebp(bytes)) return _webpSize(bytes);
    if (_isBmp(bytes)) return _bmpSize(bytes);
    return null;
  }

  static bool _byte(List<int> b, int i) => b[i] & 0xFF;

  static bool _isPng(List<int> b) =>
      _byte(b, 0) == 0x89 &&
      _byte(b, 1) == 0x50 &&
      _byte(b, 2) == 0x4E &&
      _byte(b, 3) == 0x47 &&
      _byte(b, 4) == 0x0D &&
      _byte(b, 5) == 0x0A &&
      _byte(b, 6) == 0x1A &&
      _byte(b, 7) == 0x0A;

  static int _u16Le(List<int> b, int i) => _byte(b, i) | (_byte(b, i + 1) << 8);

  static int _u16Be(List<int> b, int i) => (_byte(b, i) << 8) | _byte(b, i + 1);

  static int _u32Be(List<int> b, int i) =>
      (_byte(b, i) << 24) |
      (_byte(b, i + 1) << 16) |
      (_byte(b, i + 2) << 8) |
      _byte(b, i + 3);

  static int _u32Le(List<int> b, int i) =>
      _byte(b, i) |
      (_byte(b, i + 1) << 8) |
      (_byte(b, i + 2) << 16) |
      (_byte(b, i + 3) << 24);

  static bool _startsWithAscii(List<int> b, int offset, String text) {
    if (offset + text.length > b.length) return false;
    for (var i = 0; i < text.length; i++) {
      if (_byte(b, offset + i) != text.codeUnitAt(i)) return false;
    }
    return true;
  }

  /// PNG: IHDR luôn là chunk đầu — rộng/cao ở byte 16..24 (big-endian).
  static ImagePixelSize? _pngSize(List<int> b) {
    if (b.length < 24 || !_startsWithAscii(b, 12, 'IHDR')) return null;
    return ImagePixelSize(_u32Be(b, 16), _u32Be(b, 20));
  }

  static bool _isJpeg(List<int> b) => _byte(b, 0) == 0xFF && _byte(b, 1) == 0xD8;

  /// JPEG: quét marker tới SOF0..SOF15 (bỏ DHT/JPG/DAC) để lấy rộng/cao.
  static ImagePixelSize? _jpegSize(List<int> b) {
    var i = 2;
    while (i + 9 < b.length) {
      if (_byte(b, i) != 0xFF) {
        i++;
        continue;
      }
      final marker = _byte(b, i + 1);
      if (marker == 0xFF) {
        i++;
        continue;
      }
      // Marker không có độ dài.
      if (marker == 0xD8 || marker == 0x01 || (marker >= 0xD0 && marker <= 0xD7)) {
        i += 2;
        continue;
      }
      final len = _u16Be(b, i + 2);
      if (len < 2) return null;
      final isSof = marker >= 0xC0 &&
          marker <= 0xCF &&
          marker != 0xC4 &&
          marker != 0xC8 &&
          marker != 0xCC;
      if (isSof) {
        if (i + 9 > b.length) return null;
        return ImagePixelSize(_u16Be(b, i + 7), _u16Be(b, i + 5));
      }
      i += 2 + len;
    }
    return null;
  }

  static bool _isGif(List<int> b) =>
      _startsWithAscii(b, 0, 'GIF87a') || _startsWithAscii(b, 0, 'GIF89a');

  static ImagePixelSize? _gifSize(List<int> b) {
    if (b.length < 10) return null;
    return ImagePixelSize(_u16Le(b, 6), _u16Le(b, 8));
  }

  static bool _isWebp(List<int> b) =>
      _startsWithAscii(b, 0, 'RIFF') && _startsWithAscii(b, 8, 'WEBP');

  static ImagePixelSize? _webpSize(List<int> b) {
    if (b.length < 30) return null;
    if (_startsWithAscii(b, 12, 'VP8X')) {
      final w = 1 + (_byte(b, 24) | (_byte(b, 25) << 8) | (_byte(b, 26) << 16));
      final h = 1 + (_byte(b, 27) | (_byte(b, 28) << 8) | (_byte(b, 29) << 16));
      return ImagePixelSize(w, h);
    }
    if (_startsWithAscii(b, 12, 'VP8 ')) {
      // Frame header bắt đầu sau 20 (khung 3 byte) + 3 byte mã khởi đầu.
      return ImagePixelSize(
        _u16Le(b, 26) & 0x3FFF,
        _u16Le(b, 28) & 0x3FFF,
      );
    }
    if (_startsWithAscii(b, 12, 'VP8L')) {
      if (b.length < 25 || _byte(b, 20) != 0x2F) return null;
      final bits = _u32Le(b, 21);
      final w = (bits & 0x3FFF) + 1;
      final h = ((bits >> 14) & 0x3FFF) + 1;
      return ImagePixelSize(w, h);
    }
    return null;
  }

  static bool _isBmp(List<int> b) => _startsWithAscii(b, 0, 'BM');

  static ImagePixelSize? _bmpSize(List<int> b) {
    if (b.length < 26) return null;
    final w = _u32Le(b, 18);
    final rawH = _u32Le(b, 22);
    final h = rawH > 0x7FFFFFFF ? 0x100000000 - rawH : rawH;
    return ImagePixelSize(w, h);
  }
}

/// Hạn mức pixel cộng dồn cho **cả tài liệu** (không chỉ từng ảnh).
class ImagePixelBudget {
  ImagePixelBudget({this.limits = const ImageSafetyLimits()});

  final ImageSafetyLimits limits;

  int _usedPixels = 0;
  int _accepted = 0;
  int _rejected = 0;

  int get usedPixels => _usedPixels;
  int get acceptedCount => _accepted;
  int get rejectedCount => _rejected;

  /// Kiểm một ảnh; chỉ cộng vào ngân sách khi [ImageSafetyReport.isOk].
  ImageSafetyReport accept(Uint8List bytes) {
    if (bytes.length > limits.maxBytesPerImage) {
      _rejected++;
      return ImageSafetyReport(
        verdict: ImageSafetyVerdict.tooManyBytes,
        detail: '${bytes.length} B > trần ${limits.maxBytesPerImage} B',
      );
    }
    final size = ImageProbe.detect(bytes);
    if (size == null) {
      _rejected++;
      return const ImageSafetyReport(
        verdict: ImageSafetyVerdict.unknownFormat,
        detail: 'không đọc được kích thước pixel từ header',
      );
    }
    if (size.pixels <= 0) {
      _rejected++;
      return ImageSafetyReport(
        verdict: ImageSafetyVerdict.unknownFormat,
        size: size,
        detail: 'kích thước pixel không hợp lệ: $size',
      );
    }
    if (size.pixels > limits.maxPixelsPerImage) {
      _rejected++;
      return ImageSafetyReport(
        verdict: ImageSafetyVerdict.tooManyPixels,
        size: size,
        detail: '$size = ${size.pixels} pixel > trần '
            '${limits.maxPixelsPerImage} (≈ ${size.decodedBytesEstimate ~/ (1024 * 1024)} MB RAM khi decode)',
      );
    }
    if (_usedPixels + size.pixels > limits.maxDocumentPixels) {
      _rejected++;
      return ImageSafetyReport(
        verdict: ImageSafetyVerdict.documentBudgetExceeded,
        size: size,
        detail: 'cộng dồn ${_usedPixels + size.pixels} pixel > trần '
            '${limits.maxDocumentPixels}',
      );
    }
    _usedPixels += size.pixels;
    _accepted++;
    return ImageSafetyReport(verdict: ImageSafetyVerdict.ok, size: size);
  }
}
