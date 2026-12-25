// PDF-STUDY-EXPORT-001 · PDF ảnh từ tài liệu OCR đã lưu (THƯ-41, theo hợp đồng THƯ-40/#393).
//
// Thuần Dart: đọc JPEG (kích thước, số kênh, hướng EXIF) không giải mã pixel,
// tính ma trận `cm` để xoay đúng ảnh, và chọn cỡ trang. Không đụng đĩa.
import 'dart:io' show ZLibCodec;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'pdf_snapshot_pdf_writer.dart';

/// Trang A4 (điểm). Ảnh được co vừa khít, giữ tỉ lệ, không cắt.
const double kOcrPdfA4WidthPts = 595;
const double kOcrPdfA4HeightPts = 842;

final class JpegImageInfo {
  const JpegImageInfo({
    required this.width,
    required this.height,
    required this.components,
    required this.orientation,
  });

  final int width;
  final int height;

  /// 1 = xám, 3 = YCbCr/RGB. CMYK (4) không được hỗ trợ ở lát này.
  final int components;

  /// Giá trị EXIF Orientation 1..8 (1 nếu không có).
  final int orientation;
}

/// Đọc SOF của JPEG. Trả `null` nếu không phải JPEG hợp lệ hoặc không hỗ trợ.
JpegImageInfo? readJpegInfo(Uint8List b) {
  if (b.length < 4 || b[0] != 0xFF || b[1] != 0xD8) return null;
  var i = 2;
  var orientation = 1;
  while (true) {
    if (i >= b.length || b[i] != 0xFF) return null;
    var j = i + 1;
    while (j < b.length && b[j] == 0xFF) {
      j++; // byte đệm
    }
    if (j >= b.length) return null;
    final marker = b[j];
    i = j + 1;
    if (marker == 0xD8 || marker == 0x01 || (marker >= 0xD0 && marker <= 0xD7)) {
      continue; // marker không có độ dài
    }
    if (marker == 0xD9 || marker == 0xDA) return null; // EOI/SOS trước SOF
    if (i + 2 > b.length) return null;
    final len = (b[i] << 8) | b[i + 1];
    if (len < 2 || i + len > b.length) return null;
    final s = i + 2;
    final e = i + len;
    if (marker == 0xE1 && orientation == 1) {
      orientation = _exifOrientation(b, s, e) ?? 1;
    }
    if (marker == 0xC0 || marker == 0xC1 || marker == 0xC2) {
      if (e - s < 6) return null;
      final height = (b[s + 1] << 8) | b[s + 2];
      final width = (b[s + 3] << 8) | b[s + 4];
      final components = b[s + 5];
      if (width <= 0 || height <= 0) return null;
      if (components != 1 && components != 3) return null;
      return JpegImageInfo(
        width: width,
        height: height,
        components: components,
        orientation: orientation,
      );
    }
    i += len;
  }
}

/// Orientation trong APP1 "Exif". Chỉ đọc IFD0 tag 0x0112; sai định dạng ⇒ null.
int? _exifOrientation(Uint8List b, int s, int e) {
  if (e - s < 14) return null;
  if (b[s] != 0x45 || b[s + 1] != 0x78 || b[s + 2] != 0x69 ||
      b[s + 3] != 0x66 || b[s + 4] != 0 || b[s + 5] != 0) {
    return null;
  }
  final t = s + 6;
  final le = b[t] == 0x49 && b[t + 1] == 0x49;
  final be = b[t] == 0x4D && b[t + 1] == 0x4D;
  if (!le && !be) return null;
  int u16(int o) => le ? (b[o] | (b[o + 1] << 8)) : ((b[o] << 8) | b[o + 1]);
  int u32(int o) => le
      ? (b[o] | (b[o + 1] << 8) | (b[o + 2] << 16) | (b[o + 3] << 24))
      : ((b[o] << 24) | (b[o + 1] << 16) | (b[o + 2] << 8) | b[o + 3]);
  final ifd = t + u32(t + 4);
  if (ifd < t || ifd + 2 > e) return null;
  final count = u16(ifd);
  for (var k = 0; k < count; k++) {
    final entry = ifd + 2 + 12 * k;
    if (entry + 12 > e) break;
    if (u16(entry) == 0x0112) {
      final type = u16(entry + 2);
      final n = u32(entry + 4);
      if (type == 3 && n >= 1) {
        final v = u16(entry + 8);
        return v >= 1 && v <= 8 ? v : null;
      }
      return null;
    }
  }
  return null;
}

/// Ma trận `cm` đặt ảnh (đơn vị 1×1) lên trang W×H điểm, đã tính hướng EXIF.
/// Quy ước: đỉnh trên-trái của ảnh lưu trữ nằm ở (u=0, v=1) của đơn vị ảnh.
/// Chỉ các hướng 1, 3, 6, 8 (xoay) được hỗ trợ; hướng lật (2, 4, 5, 7) trả `null`.
List<double>? pdfImageMatrixForOrientation(int orientation, double w, double h) {
  switch (orientation) {
    case 1:
      return [w, 0, 0, h, 0, 0];
    case 3:
      return [-w, 0, 0, -h, w, h];
    case 6:
      return [0, -h, w, 0, 0, h];
    case 8:
      return [0, h, -w, 0, w, 0];
    default:
      return null;
  }
}

/// Cỡ trang (điểm) khi co ảnh vừa A4, giữ tỉ lệ. [visW]/[visH] là pixel sau xoay.
({double w, double h}) fitImageToA4(int visW, int visH) {
  final s = [
    kOcrPdfA4WidthPts / visW,
    kOcrPdfA4HeightPts / visH,
  ].reduce((a, b) => a < b ? a : b);
  return (w: visW * s, h: visH * s);
}

/// Chuyển bytes của một ảnh trang thành [PdfImagePage], hoặc `null` nếu không
/// dùng được. JPEG hợp lệ đi thẳng (DCTDecode, không giải mã). Mọi định dạng
/// khác được giải mã từng trang, nền trắng cho vùng trong suốt.
PdfImagePage? pdfImagePageFromBytes(Uint8List bytes) {
  final jpeg = readJpegInfo(bytes);
  if (jpeg != null && const {1, 3, 6, 8}.contains(jpeg.orientation)) {
    final swap = jpeg.orientation == 6 || jpeg.orientation == 8;
    final size = fitImageToA4(
      swap ? jpeg.height : jpeg.width,
      swap ? jpeg.width : jpeg.height,
    );
    return PdfImagePage(
      pixelWidth: jpeg.width,
      pixelHeight: jpeg.height,
      components: jpeg.components,
      payload: bytes,
      isJpeg: true,
      pageWidthPts: size.w,
      pageHeightPts: size.h,
      matrix: pdfImageMatrixForOrientation(jpeg.orientation, size.w, size.h)!,
    );
  }
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  final oriented = img.bakeOrientation(decoded);
  final w = oriented.width;
  final h = oriented.height;
  if (w <= 0 || h <= 0) return null;
  final rgb = Uint8List(w * h * 3);
  var o = 0;
  for (final px in oriented) {
    final a = _clampByte(px.a.toInt());
    final inv = 255 - a;
    rgb[o++] = _clampByte((px.r.toInt() * a + 255 * inv) ~/ 255);
    rgb[o++] = _clampByte((px.g.toInt() * a + 255 * inv) ~/ 255);
    rgb[o++] = _clampByte((px.b.toInt() * a + 255 * inv) ~/ 255);
  }
  final size = fitImageToA4(w, h);
  return PdfImagePage(
    pixelWidth: w,
    pixelHeight: h,
    components: 3,
    payload: Uint8List.fromList(ZLibCodec(level: 6).encode(rgb)),
    isJpeg: false,
    pageWidthPts: size.w,
    pageHeightPts: size.h,
    matrix: [size.w, 0, 0, size.h, 0, 0],
  );
}

int _clampByte(int v) => v < 0 ? 0 : (v > 255 ? 255 : v);
