import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:in4up/features/ocr/ocr_scan_pdf.dart';

({String header, Uint8List data}) _stream(Uint8List pdf, int number) {
  final text = latin1.decode(pdf);
  final start = text.indexOf('$number 0 obj\n');
  expect(start, greaterThan(-1));
  final marker = text.indexOf('\nstream\n', start);
  expect(marker, greaterThan(start));
  final dataStart = marker + '\nstream\n'.length;
  final end = text.indexOf('\nendstream', dataStart);
  expect(end, greaterThan(dataStart));
  final header = text.substring(start, marker);
  final length = int.parse(
    RegExp(r'/Length (\d+)').firstMatch(header)!.group(1)!,
  );
  expect(end - dataStart, length, reason: 'stream $number length mismatch');
  return (header: header, data: Uint8List.sublistView(pdf, dataStart, end));
}

void main() {
  late Directory root;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('ocr-camera-pdf-');
  });
  tearDown(() => root.delete(recursive: true));

  Future<List<String>> images(int count, {bool png = false}) async {
    final paths = <String>[];
    for (var i = 1; i <= count; i++) {
      final image = img.Image(width: 12, height: 8);
      img.fill(image, color: img.ColorRgb8(i * 4, 30, 40));
      final file = File('${root.path}/page-$i.${png ? 'png' : 'jpg'}');
      await file.writeAsBytes(
        png ? img.encodePng(image) : img.encodeJpg(image, quality: 95),
      );
      paths.add(file.path);
    }
    return paths;
  }

  for (final count in [11, 21, 50]) {
    test(
      '$count PDF pages preserve order, image payloads and valid xref',
      () async {
        final input = await images(count);
        final output = File('${root.path}/study-$count.pdf');
        final progress = <String>[];
        await writeOcrScanPdf(
          imagePaths: input,
          destination: output.path,
          title: 'Báo cáo 📖',
          onProgress: (done, total) => progress.add('$done/$total'),
        );
        final pdf = await output.readAsBytes();
        final text = latin1.decode(pdf);
        expect(text.startsWith('%PDF-1.7\n%'), isTrue);
        expect(text.trimRight().endsWith('%%EOF'), isTrue);
        expect(text, contains('/Count $count'));
        final kids = RegExp(r'/Kids \[(.*?)\]').firstMatch(text)!.group(1)!;
        expect(kids.trim().split(RegExp(r'\s+')), [
          for (var i = 0; i < count; i++) ...['${3 + i * 3}', '0', 'R'],
        ]);
        expect(progress, [for (var i = 1; i <= count; i++) '$i/$count']);
        for (var i = 0; i < count; i++) {
          final page = 3 + i * 3;
          final pageText = text.substring(
            text.indexOf('$page 0 obj'),
            text.indexOf('endobj', text.indexOf('$page 0 obj')),
          );
          expect(pageText, contains('/MediaBox [0 0 842 561.33]'));
          expect(pageText, contains('/Contents ${page + 1} 0 R'));
          final content = _stream(pdf, page + 1);
          expect(
            latin1.decode(content.data),
            'q 842 0 0 561.33 0 0 cm /Im0 Do Q\n',
          );
          expect(latin1.decode(content.data), isNot(contains('BT')));
          final image = _stream(pdf, page + 2);
          expect(image.header, contains('/Subtype /Image'));
          expect(image.header, contains('/Filter /DCTDecode'));
          expect(image.header, contains('/Width 12 /Height 8'));
          final decoded = img.decodeJpg(image.data)!;
          expect(decoded.getPixel(0, 0).r, closeTo((i + 1) * 4, 4));
        }
        final xrefAt = text.lastIndexOf('\nxref\n') + 1;
        expect(text, contains('startxref\n$xrefAt\n'));
        final size = int.parse(
          RegExp(r'xref\n0 (\d+)\n').firstMatch(text)!.group(1)!,
        );
        expect(size, 4 + count * 3);
        final xrefHeader = 'xref\n0 $size\n';
        var cursor = text.indexOf(xrefHeader) + xrefHeader.length;
        for (var n = 0; n < size; n++) {
          final offset = int.parse(text.substring(cursor, cursor + 10));
          if (n > 0)
            expect(
              text.substring(offset, offset + '$n 0 obj'.length),
              '$n 0 obj',
            );
          cursor += 20;
        }
        expect(
          text,
          contains('/Title <FEFF004200e1006f0020006300e1006f0020d83ddcd6>'),
        );
        expect(text, isNot(contains('/Font')));
        expect(text, isNot(contains('/ToUnicode')));
      },
    );
  }

  test('PNG transparency is flattened and EXIF/GPS is not embedded', () async {
    final png = img.Image(width: 10, height: 12, numChannels: 4);
    img.fill(png, color: img.ColorRgba8(255, 0, 0, 0));
    final source = File('${root.path}/transparent.png');
    await source.writeAsBytes(img.encodePng(png));
    final output = File('${root.path}/transparent.pdf');
    await writeOcrScanPdf(imagePaths: [source.path], destination: output.path);
    final pdf = await output.readAsBytes();
    final image = _stream(pdf, 5);
    expect(image.header, contains('/ColorSpace /DeviceRGB'));
    final decoded = img.decodeJpg(image.data)!;
    expect(decoded.getPixel(0, 0).r, greaterThan(245));
    expect(decoded.getPixel(0, 0).g, greaterThan(245));
    expect(decoded.getPixel(0, 0).b, greaterThan(245));
    final exif = img.ExifData();
    exif.imageIfd.orientation = 6;
    exif.gpsIfd.gpsLatitudeRef = 'N';
    final withExif = img.Image(width: 12, height: 8);
    img.fill(withExif, color: img.ColorRgb8(120, 60, 20));
    withExif.exif = exif;
    final jpeg = File('${root.path}/metadata.jpg');
    await jpeg.writeAsBytes(img.encodeJpg(withExif));
    final clean = File('${root.path}/clean.pdf');
    await writeOcrScanPdf(imagePaths: [jpeg.path], destination: clean.path);
    final cleanStream = _stream(await clean.readAsBytes(), 5);
    expect(cleanStream.header, contains('/Width 8 /Height 12'));
    expect(img.decodeJpgExif(cleanStream.data), isNull);
    expect(latin1.decode(cleanStream.data), isNot(contains('GPS')));
  });

  test('failure/cancellation never publishes an incomplete PDF', () async {
    final input = await images(2);
    final missing = File('${root.path}/missing.pdf');
    await expectLater(
      writeOcrScanPdf(
        imagePaths: [input.first, '${root.path}/absent.jpg'],
        destination: missing.path,
      ),
      throwsA(isA<FileSystemException>()),
    );
    expect(await missing.exists(), isFalse);
    final output = File('${root.path}/cancel.pdf');
    var progress = 0;
    await expectLater(
      writeOcrScanPdf(
        imagePaths: input,
        destination: output.path,
        onProgress: (done, total) => progress = done,
        isCurrent: () => progress < 1,
      ),
      throwsA(isA<OcrScanPdfCancelled>()),
    );
    expect(await output.exists(), isFalse);
    expect(
      (await root.list().toList()).where(
        (entry) => entry.path.contains('.ocr-pdf-'),
      ),
      isEmpty,
    );
    await expectLater(
      writeOcrScanPdf(
        imagePaths: List.filled(51, input.first),
        destination: output.path,
      ),
      throwsFormatException,
    );
  });
}
