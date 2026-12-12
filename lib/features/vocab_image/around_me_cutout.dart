// lib/features/vocab_image/around_me_cutout.dart
//
// VOCAB-CUTOUT-001 (THƯ-15 · P1) — crop vật chính + tách nền Around Me.
//
// Thuần Dart, không phụ thuộc Flutter ⇒ unit-test nhanh và chạy trong
// isolate qua `compute`, đúng chuẩn hoá ảnh Around Me (ADR-0097:
// decode/normalize chạy trong worker isolate).
//
// Quy tắc an toàn (theo thư THƯ-15):
//   * crop chỉ THU HẸP vùng vật chính — KHÔNG hứa nhận diện chủ thể;
//   * tách nền tái dụng BackgroundRemovalService (ML Kit trên thiết bị) —
//     bước này KHÔNG gửi ảnh qua mạng;
//   * preview tách nền hiển thị trên nền trắng #FFFFFF; ảnh LƯU là PNG
//     alpha GỐC (ảnh ghép trắng chỉ là cách HIỂN THỊ preview — xem
//     ADR-0102);
//   * bất cứ lỗi nào (không giải mã, vùng rỗng/vượt ảnh, mã hoá lỗi)
//     ⇒ trả null, caller GIỮ ẢNH GỐC — không làm mất ảnh người dùng.

import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:image/image.dart' as img;

/// Cạnh dài nhất của ảnh Around Me sau chuẩn hoá (giống prepareAroundMePhoto).
const int kAroundMeCutoutMaxEdge = 1024;

/// Trọng lượng JPEG khi mã hoá ảnh crop (giống chuẩn hoá Around Me).
const int kAroundMeCutoutJpegQuality = 85;

/// Trọng lượng JPEG khi chuẩn hoá ảnh gốc — giới hạn input giống
/// `prepareAroundMePhoto` (≤12 MiB, ≤24 M pixel).
const int kAroundMeCutoutMaxBytes = 12 * 1024 * 1024;
const int kAroundMeCutoutMaxPixels = 24000000;

/// Crop vùng [x, y, w, h] (pixel ảnh thật) thành JPEG mới.
///
/// [x]/[y] là góc trên-trái, [w]/[h] là kích thước vùng (pixel). Vùng phải
/// nằm HOÀN TOÀN trong ảnh; vùng rỗng hoặc vượt ảnh ⇒ null.
///
/// Trả null khi không giải mã được, vùng không hợp lệ, vượt giới hạn hoặc
/// mã hoá lỗi ⇒ caller giữ ảnh gốc (không crop bậy).
Uint8List? cropAroundMeImage(
  Uint8List bytes,
  int x,
  int y,
  int w,
  int h,
) {
  if (bytes.isEmpty || bytes.length > kAroundMeCutoutMaxBytes) return null;
  if (w <= 0 || h <= 0) return null;
  try {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;
    if (decoded.width < 1 || decoded.height < 1) return null;
    if (x < 0 || y < 0 || x + w > decoded.width || y + h > decoded.height) {
      return null;
    }
    final rect = Rect.fromLTWH(x.toDouble(), y.toDouble(), w.toDouble(), h.toDouble());
    final cropped = img.cropImage(decoded, rect);
    if (cropped == null || cropped.width < 1 || cropped.height < 1) return null;
    return Uint8List.fromList(
      img.encodeJpg(cropped, quality: kAroundMeCutoutJpegQuality),
    );
  } catch (_) {
    return null;
  }
}

/// Chuẩn hoá ảnh crop đã có (đảm bảo cạnh dài ≤ [kAroundMeCutoutMaxEdge])
/// — dùng khi crop vùng rất dài/rộng vượt giới hạn chuẩn hoá thông thường.
/// Ảnh đã nằm trong giới hạn ⇒ giữ nguyên (không làm tình hình tệ đi).
Uint8List? normalizeAroundMeCutout(Uint8List bytes) {
  if (bytes.isEmpty || bytes.length > kAroundMeCutoutMaxBytes) return null;
  try {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;
    var image = decoded;
    final maxEdge = image.width > image.height ? image.width : image.height;
    if (maxEdge > kAroundMeCutoutMaxEdge) {
      image = image.width >= image.height
          ? img.copyResize(image, width: kAroundMeCutoutMaxEdge)
          : img.copyResize(image, height: kAroundMeCutoutMaxEdge);
    }
    return Uint8List.fromList(
      img.encodeJpg(image, quality: kAroundMeCutoutJpegQuality),
    );
  } catch (_) {
    return null;
  }
}

/// Bộ nhớ đóng gói tham số crop cho `compute` (isolate-safe record).
Uint8List? cropAroundMeImageArgs((
  Uint8List bytes,
  int x,
  int y,
  int w,
  int h,
) args) =>
    cropAroundMeImage(args.$1, args.$2, args.$3, args.$4, args.$5);

/// Ảnh tách nền (PNG alpha) có kích thước hợp lệ cho việc preview/lưu.
/// Đảm bảo cạnh dài ≤ [kAroundMeCutoutMaxEdge]; ảnh đã nhỏ ⇒ giữ nguyên.
/// Trả null khi không giải mã được (caller giữ ảnh gốc).
Uint8List? normalizeAroundMeCutoutPng(Uint8List pngBytes) {
  if (pngBytes.isEmpty) return null;
  try {
    final decoded = img.decodeImage(pngBytes);
    if (decoded == null) return null;
    var image = decoded;
    final maxEdge = image.width > image.height ? image.width : image.height;
    if (maxEdge > kAroundMeCutoutMaxEdge) {
      image = image.width >= image.height
          ? img.copyResize(image, width: kAroundMeCutoutMaxEdge)
          : img.copyResize(image, height: kAroundMeCutoutMaxEdge);
    }
    // Giữ kênh alpha (PNG) — đây là ảnh LƯU; preview nền trắng do UI
    // hiển thị trên Container trắng (không ghép lại ở đây).
    return Uint8List.fromList(img.encodePng(image));
  } catch (_) {
    return null;
  }
}
