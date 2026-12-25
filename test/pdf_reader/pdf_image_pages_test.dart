// PDF-STUDY-EXPORT-001: JPEG/EXIF/ma trận hướng/cỡ trang — kiểm bằng số, không bằng mắt.
import 'dart:io' show ZLibDecoder;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:in4up/features/pdf_reader/services/pdf_image_pages.dart';

Uint8List _jpeg({int w = 40, int h = 30}) {
  final image = img.Image(width: w, height: h);
  img.fill(image, color: img.ColorRgb8(200, 30, 30));
  return Uint8List.fromList(img.encodeJpg(image));
}

/// Chèn APP1 Exif (IFD0 có tag Orientation = [orientation]) ngay sau SOI.
Uint8List _withExifOrientation(Uint8List jpeg, int orientation) {
  final payload = <int>[
    0x45, 0x78, 0x69, 0x66, 0, 0, // "Exif\0\0"
    0x49, 0x49, 0x2A, 0x00, 0x08, 0x00, 0x00, 0x00, // II*\0, IFD0 @ 8
    0x01, 0x00, // 1 entry
    0x12, 0x01, 0x03, 0x00, 0x01, 0x00, 0x00, 0x00, orientation, 0x00, 0x00, 0x00,
    0x00, 0x00, 0x00, 0x00, // next IFD = 0
  ];
  final len = payload.length + 2;
  final app1 = <int>[0xFF, 0xE1, len >> 8, len & 0xFF, ...payload];
  return Uint8List.fromList([...jpeg.sublist(0, 2), ...app1, ...jpeg.sublist(2)]);
}

/// Áp `cm` lên điểm đơn vị (u, v) → toạ độ trang.
List<double> _apply(List<double> m, double u, double v) => [
      m[0] * u + m[2] * v + m[4],
      m[1] * u + m[3] * v + m[5],
    ];

void main() {
  test('đọc SOF: kích thước, 3 kênh, không EXIF ⇒ orientation 1', () {
    final info = readJpegInfo(_jpeg(w: 40, h: 30))!;
    expect(info.width, 40);
    expect(info.height, 30);
    expect(info.components, 3);
    expect(info.orientation, 1);
  });

  test('đọc EXIF Orientation từ APP1', () {
    final info = readJpegInfo(_withExifOrientation(_jpeg(), 6))!;
    expect(info.orientation, 6);
    expect(readJpegInfo(_withExifOrientation(_jpeg(), 8))!.orientation, 8);
  });

  test('không phải JPEG hoặc bị cắt cụt ⇒ null, không ném', () {
    expect(readJpegInfo(Uint8List.fromList([1, 2, 3, 4, 5])), isNull);
    final cut = _jpeg().sublist(0, 20);
    expect(readJpegInfo(cut), isNull);
  });

  test('ma trận hướng 1: góc trên-trái ảnh ở trên-trái trang', () {
    final m = pdfImageMatrixForOrientation(1, 100, 200)!;
    expect(_apply(m, 0, 1), [0, 200]);
    expect(_apply(m, 1, 0), [100, 0]);
  });

  test('ma trận hướng 6 (xoay 90° theo chiều kim): góc trên-trái ảnh sang trên-phải', () {
    final m = pdfImageMatrixForOrientation(6, 100, 200)!;
    expect(_apply(m, 0, 1), [100, 200]);
    expect(_apply(m, 1, 1), [100, 0]);
    expect(_apply(m, 0, 0), [0, 200]);
  });

  test('ma trận hướng 8 (xoay ngược chiều kim): góc trên-trái ảnh sang dưới-trái', () {
    final m = pdfImageMatrixForOrientation(8, 100, 200)!;
    expect(_apply(m, 0, 1), [0, 0]);
    expect(_apply(m, 1, 1), [0, 200]);
    expect(_apply(m, 0, 0), [100, 0]);
  });

  test('hướng lật (2,4,5,7) không được giả vờ hỗ trợ', () {
    for (final o in [2, 4, 5, 7]) {
      expect(pdfImageMatrixForOrientation(o, 100, 100), isNull);
    }
  });

  test('JPEG orientation 6: trang lấy khổ theo ảnh đã xoay, giữ tỉ lệ', () {
    // 40×30 px, xoay 90° ⇒ hiển thị 30×40 (cao hơn rộng).
    final page = pdfImagePageFromBytes(_withExifOrientation(_jpeg(), 6))!;
    expect(page.isJpeg, isTrue);
    expect(page.components, 3);
    expect(page.pageHeightPts, greaterThan(page.pageWidthPts));
    expect(page.pageWidthPts / page.pageHeightPts, closeTo(30 / 40, 1e-9));
    expect(page.pageHeightPts, lessThanOrEqualTo(842 + 1e-9));
  });

  test('PNG RGBA trong suốt: giải mã, nền trắng, nén Flate, đủ byte', () {
    final image = img.Image(width: 4, height: 2, numChannels: 4);
    img.fill(image, color: img.ColorRgba8(0, 0, 0, 0)); // trong suốt
    img.fillRect(image, x1: 0, y1: 0, x2: 1, y2: 1, color: img.ColorRgba8(10, 20, 30, 255));
    final page = pdfImagePageFromBytes(Uint8List.fromList(img.encodePng(image)))!;
    expect(page.isJpeg, isFalse);
    expect(page.components, 3);
    expect(page.pixelWidth, 4);
    expect(page.pixelHeight, 2);
    final raw = ZLibDecoder().convert(page.payload);
    expect(raw.length, 4 * 2 * 3);
    // Pixel (0,0) đặc ⇒ đúng màu; pixel (3,1) trong suốt ⇒ trắng.
    expect(raw.sublist(0, 3), [10, 20, 30]);
    expect(raw.sublist(raw.length - 3), [255, 255, 255]);
  });

  test('dữ liệu rác ⇒ null (bỏ trang), không ném', () {
    expect(pdfImagePageFromBytes(Uint8List.fromList(List.filled(64, 7))), isNull);
  });
}
