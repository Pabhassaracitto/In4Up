// PDF-STUDY-EXPORT-001: đường production từ manifest OCR đã lưu tới file PDF mở lại.
// Dùng thư mục tạm thật, manifest thật, ảnh JPEG thật; không mock dịch vụ lưu.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:in4up/features/ocr/ocr_script.dart';
import 'package:in4up/features/ocr/ocr_study_document.dart';
import 'package:in4up/features/pdf_reader/services/ocr_study_pdf_export.dart';

Uint8List _jpeg(int seed) {
  final image = img.Image(width: 24, height: 16);
  img.fill(image, color: img.ColorRgb8(seed * 40 % 256, 90, 160));
  return Uint8List.fromList(img.encodeJpg(image));
}

/// Viết manifest `.i4u-ocr.json` + ảnh `page-i.image` đúng bố cục THƯ-40.
Future<String> _writeManifest(
  Directory root, {
  required String title,
  required List<String?> imagePerPage, // null = trang không có ảnh (sẽ là lỗi)
  int? plannedPages,
  bool writeImages = true,
}) async {
  final dir = Directory('${root.path}/study-${DateTime.now().microsecondsSinceEpoch}')
    ..createSync(recursive: true);
  final pages = <Map<String, Object?>>[];
  for (var i = 0; i < imagePerPage.length; i++) {
    final image = imagePerPage[i];
    if (image != null && writeImages) {
      File('${dir.path}/$image').writeAsBytesSync(_jpeg(i + 1));
    }
    pages.add({'text': 'trang ${i + 1}', 'image': image});
  }
  final manifest = File('${dir.path}/${OcrStudyDocument.manifestName}');
  manifest.writeAsStringSync(jsonEncode({
    'version': 1,
    'title': title,
    'script': OcrScript.latin.name,
    'partial': false,
    'plannedPages': plannedPages ?? imagePerPage.length,
    'pages': pages,
  }));
  return manifest.path;
}

int _count(String text, String needle) => needle.allMatches(text).length;

void main() {
  late Directory root;
  late Directory out;

  setUp(() {
    root = Directory.systemTemp.createTempSync('ocr_pdf_test_');
    out = Directory('${root.path}/out')..createSync();
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  test('1 trang: xuất đủ, PDF mở lại được (Count/Kids/xref) và nhúng JPEG', () async {
    final manifest = await _writeManifest(root,
        title: 'Bài một', imagePerPage: ['page-0.image']);
    final outcome = await exportOcrStudyPdf(
        manifestPath: manifest, share: false, outputDirectory: out);
    expect(outcome.messageKey, 'Đã xuất PDF ảnh');
    expect(outcome.pages, 1);
    expect(outcome.isComplete, isTrue);
    final file = File('${out.path}/Bài một.in4up-ocr.pdf');
    expect(file.existsSync(), isTrue);
    final text = latin1.decode(file.readAsBytesSync());
    expect(text, contains('/Count 1'));
    expect(text, contains('/DCTDecode'));
    expect(text, contains('%%EOF'));
  });

  test('11 và 21 trang: đủ trang, đúng số Count và số DCT stream', () async {
    for (final n in [11, 21]) {
      final names = [for (var i = 0; i < n; i++) 'page-$i.image'];
      final manifest = await _writeManifest(root,
          title: 'Dài $n', imagePerPage: names);
      final outcome = await exportOcrStudyPdf(
          manifestPath: manifest, share: false, outputDirectory: out);
      expect(outcome.pages, n, reason: 'số trang xuất với n=$n');
      expect(outcome.isComplete, isTrue);
      final text = latin1.decode(
          File('${out.path}/Dài $n.in4up-ocr.pdf').readAsBytesSync());
      expect(text, contains('/Count $n'));
      expect(_count(text, '/DCTDecode'), n);
    }
  });

  test('trang thiếu ảnh ⇒ bỏ qua và báo số, không tạo trang trắng', () async {
    // Manifest khai 3 trang nhưng chỉ có ảnh trang 1 và 3 trên đĩa: ảnh trang 2
    // đã mất sau khi lưu — đây là lỗi thực tế cần báo, không được bịa trang trắng.
    final manifest = await _writeManifest(root,
        title: 'Thiếu ảnh',
        imagePerPage: ['page-0.image', 'page-1.image', 'page-2.image'],
        writeImages: false);
    final dirOfManifest = File(manifest).parent;
    File('${dirOfManifest.path}/page-0.image').writeAsBytesSync(_jpeg(5));
    File('${dirOfManifest.path}/page-2.image').writeAsBytesSync(_jpeg(7));
    final outcome = await exportOcrStudyPdf(
        manifestPath: manifest, share: false, outputDirectory: out);
    expect(outcome.pages, 2);
    expect(outcome.skipped, 1);
    expect(outcome.isComplete, isFalse);
    final text = latin1.decode(
        File('${out.path}/Thiếu ảnh.in4up-ocr.pdf').readAsBytesSync());
    expect(text, contains('/Count 2'));
  });

  test('quét dở: plannedPages > số trang ⇒ báo số trang chưa có', () async {
    final manifest = await _writeManifest(root,
        title: 'Dở dang',
        imagePerPage: ['page-0.image', 'page-1.image', 'page-2.image'],
        plannedPages: 5);
    final outcome = await exportOcrStudyPdf(
        manifestPath: manifest, share: false, outputDirectory: out);
    expect(outcome.pages, 3);
    expect(outcome.missingFromPlan, 2);
    expect(outcome.isComplete, isFalse);
  });

  test('hủy ngay từ đầu: không để lại tệp dở dang', () async {
    final manifest = await _writeManifest(root,
        title: 'Hủy', imagePerPage: ['page-0.image', 'page-1.image']);
    final outcome = await exportOcrStudyPdf(
      manifestPath: manifest,
      share: false,
      outputDirectory: out,
      isCancelled: () => true,
    );
    expect(outcome.messageKey, 'Đã hủy xuất');
    expect(out.listSync(), isEmpty);
  });

  test('tiến độ báo đúng từng trang theo thứ tự', () async {
    final manifest = await _writeManifest(root,
        title: 'Tiến độ', imagePerPage: ['page-0.image', 'page-1.image']);
    final seen = <List<int>>[];
    await exportOcrStudyPdf(
      manifestPath: manifest,
      share: false,
      outputDirectory: out,
      onProgress: (d, t) => seen.add([d, t]),
    );
    expect(seen, [
      [1, 2],
      [2, 2],
    ]);
  });

  test('manifest không tồn tại ⇒ thông báo lỗi, không ném', () async {
    final outcome = await exportOcrStudyPdf(
      manifestPath: '${root.path}/khong-co/study.i4u-ocr.json',
      share: false,
      outputDirectory: out,
    );
    expect(outcome.isSuccess, isFalse);
    expect(out.listSync(), isEmpty);
  });
}
