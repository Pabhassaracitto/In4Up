import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'ocr_scan_session.dart';
import 'ocr_study_document.dart';
import 'ocr_study_store.dart';

class OcrScanPdfCancelled implements Exception {
  const OcrScanPdfCancelled();
}

/// Writes one image per page, in order, without an OCR text layer. JPEGs are
/// embedded directly when safe (no EXIF/GPS); other images are converted one
/// at a time. The PDF is streamed to disk and only published when complete.
Future<void> writeOcrScanPdf({
  required List<String> imagePaths,
  required String destination,
  String? title,
  bool Function()? isCurrent,
  void Function(int done, int total)? onProgress,
}) async {
  if (imagePaths.isEmpty ||
      imagePaths.length > OcrScanLimits.maxDocumentPages) {
    throw const FormatException('Invalid OCR PDF page count');
  }
  final target = File(destination);
  if (await target.exists()) {
    throw FileSystemException(
      'OCR PDF destination already exists',
      destination,
    );
  }
  var totalBytes = 0;
  for (final path in imagePaths) {
    final file = File(path);
    if (!await file.exists())
      throw FileSystemException('OCR image missing', path);
    final size = await file.length();
    if (size <= 0 || size > 16 * 1024 * 1024) {
      throw FormatException('Invalid OCR PDF image size: $path');
    }
    totalBytes += size;
    if (totalBytes > OcrStudyStore.maxImageBytes) {
      throw const FormatException('OCR PDF images exceed storage budget');
    }
  }

  final parent = target.parent;
  await parent.create(recursive: true);
  final staging = await parent.createTemp('.ocr-pdf-');
  final file = File(p.join(staging.path, 'document.pdf'));
  RandomAccessFile? output;
  try {
    output = await file.open(mode: FileMode.write);
    final sink = _PdfSink(output);
    final count = imagePaths.length;
    final infoNumber = 3 + count * 3;
    final offsets = List<int>.filled(infoNumber + 1, 0);
    await sink.writeString('%PDF-1.7\n%');
    await sink.write(const [0xE2, 0xE3, 0xCF, 0xD3, 0x0A]);

    Future<void> object(int number, String body) async {
      offsets[number] = sink.position;
      await sink.writeString('$number 0 obj\n$body\nendobj\n');
    }

    await object(1, '<< /Type /Catalog /Pages 2 0 R >>');
    final kids = [for (var i = 0; i < count; i++) '${3 + i * 3} 0 R'].join(' ');
    await object(2, '<< /Type /Pages /Count $count /Kids [$kids] >>');
    for (var i = 0; i < count; i++) {
      if (isCurrent != null && !isCurrent()) throw const OcrScanPdfCancelled();
      final page = await _readPage(imagePaths[i]);
      final pageNumber = 3 + i * 3;
      final contentNumber = pageNumber + 1;
      final imageNumber = pageNumber + 2;
      final width = _number(page.width);
      final height = _number(page.height);
      await object(
        pageNumber,
        '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 $width $height]'
        ' /Resources << /XObject << /Im0 $imageNumber 0 R >> >>'
        ' /Contents $contentNumber 0 R >>',
      );
      final content = utf8.encode('q $width 0 0 $height 0 0 cm /Im0 Do Q\n');
      offsets[contentNumber] = sink.position;
      await sink.writeString(
        '$contentNumber 0 obj\n<< /Length ${content.length} >>\nstream\n',
      );
      await sink.write(content);
      await sink.writeString('\nendstream\nendobj\n');
      offsets[imageNumber] = sink.position;
      await sink.writeString(
        '$imageNumber 0 obj\n<< /Type /XObject /Subtype /Image'
        ' /Width ${page.pixelWidth} /Height ${page.pixelHeight}'
        ' /ColorSpace ${page.gray ? '/DeviceGray' : '/DeviceRGB'}'
        ' /BitsPerComponent 8 /Filter /DCTDecode /Length ${page.jpeg.length} >>\nstream\n',
      );
      await sink.write(page.jpeg);
      await sink.writeString('\nendstream\nendobj\n');
      onProgress?.call(i + 1, count);
    }
    final metadata = StringBuffer('<< /Producer (In4Up)');
    if (title != null && title.trim().isNotEmpty) {
      metadata.write(' /Title ${_pdfText(title.trim())}');
    }
    metadata.write(' >>');
    await object(infoNumber, metadata.toString());
    final xref = sink.position;
    await sink.writeString('xref\n0 ${infoNumber + 1}\n0000000000 65535 f \n');
    for (var i = 1; i <= infoNumber; i++) {
      await sink.writeString(
        '${offsets[i].toString().padLeft(10, '0')} 00000 n \n',
      );
    }
    await sink.writeString(
      'trailer\n<< /Size ${infoNumber + 1} /Root 1 0 R'
      ' /Info $infoNumber 0 R >>\nstartxref\n$xref\n%%EOF\n',
    );
    await output.flush();
    await output.close();
    output = null;
    if (isCurrent != null && !isCurrent()) throw const OcrScanPdfCancelled();
    await file.rename(destination);
  } finally {
    if (output != null) await output.close();
    if (await staging.exists()) await staging.delete(recursive: true);
  }
}

/// Explicit user action only. The share sheet is allowed to send the file to a
/// destination chosen by the user; OCR never uploads it automatically.
Future<void> shareOcrScanPdf(List<OcrStudyPage> pages, String title) async {
  if (pages.isEmpty ||
      pages.any((page) => page.imagePath?.isNotEmpty != true)) {
    throw const FormatException('OCR PDF requires every page image');
  }
  final root = await getTemporaryDirectory();
  await _removeOldExports(root);
  final directory = await root.createTemp('ocr-pdf-');
  final safe = title.replaceAll(RegExp(r'[/\\:*?"<>|\x00-\x1F]'), '_').trim();
  final base = safe.isEmpty
      ? 'ocr-scan'
      : String.fromCharCodes(safe.runes.take(80));
  final path = p.join(directory.path, '$base.pdf');
  try {
    await writeOcrScanPdf(
      imagePaths: [for (final page in pages) page.imagePath!],
      destination: path,
      title: title,
    );
    await SharePlus.instance.share(ShareParams(files: [XFile(path)]));
  } catch (_) {
    if (await directory.exists()) await directory.delete(recursive: true);
    rethrow;
  }
  // Keep the file in app cache after the intent returns: Android recipients can
  // still be reading it asynchronously. Old exports are pruned on the next use.
}

Future<void> _removeOldExports(Directory root) async {
  try {
    await for (final entry in root.list()) {
      if (entry is! Directory || !p.basename(entry.path).startsWith('ocr-pdf-'))
        continue;
      final stat = await entry.stat();
      if (DateTime.now().difference(stat.modified) > const Duration(days: 1)) {
        await entry.delete(recursive: true);
      }
    }
  } catch (_) {
    // Cache cleanup is best effort; never delete a source or fail an export.
  }
}

class _PdfSink {
  _PdfSink(this.file);
  final RandomAccessFile file;
  int position = 0;

  Future<void> write(List<int> bytes) async {
    await file.writeFrom(bytes);
    position += bytes.length;
  }

  Future<void> writeString(String value) => write(utf8.encode(value));
}

class _PdfPage {
  const _PdfPage(this.jpeg, this.pixelWidth, this.pixelHeight, this.gray);
  final Uint8List jpeg;
  final int pixelWidth;
  final int pixelHeight;
  final bool gray;

  double get width =>
      pixelWidth >= pixelHeight ? 842.0 : 842.0 * pixelWidth / pixelHeight;
  double get height =>
      pixelHeight >= pixelWidth ? 842.0 : 842.0 * pixelHeight / pixelWidth;
}

Future<_PdfPage> _readPage(String path) async {
  final bytes = await File(path).readAsBytes();
  if (bytes.length > 16 * 1024 * 1024) {
    throw FormatException('OCR PDF image too large: $path');
  }
  final decoder = img.findDecoderForData(bytes);
  final info = decoder?.startDecode(bytes);
  if (info == null ||
      info.width < 1 ||
      info.height < 1 ||
      info.width > 24000000 ~/ info.height) {
    throw FormatException('Invalid OCR PDF image: $path');
  }
  if (decoder is img.JpegDecoder &&
      bytes.length >= 2 &&
      bytes[bytes.length - 2] == 0xFF &&
      bytes[bytes.length - 1] == 0xD9) {
    final components = decoder.info?.numComponents ?? 0;
    if ((components == 1 || components == 3) && !_jpegHasMetadata(bytes)) {
      return _PdfPage(bytes, info.width, info.height, components == 1);
    }
  }
  var decoded = decoder!.decodeFrame(0);
  if (decoded == null) throw FormatException('Invalid OCR PDF image: $path');
  if (decoded.exif.imageIfd.hasOrientation &&
      decoded.exif.imageIfd.orientation != 1) {
    decoded = img.bakeOrientation(decoded);
  }
  if (decoded.hasAlpha) {
    final clean = img.Image(
      width: decoded.width,
      height: decoded.height,
      numChannels: 3,
    );
    img.fill(clean, color: img.ColorRgb8(255, 255, 255));
    img.compositeImage(clean, decoded);
    decoded = clean;
  }
  decoded.exif = img.ExifData();
  decoded.iccProfile = null;
  // The pinned encoder writes a three-component JPEG, even for grayscale input.
  final jpeg = Uint8List.fromList(img.encodeJpg(decoded, quality: 92));
  return _PdfPage(jpeg, decoded.width, decoded.height, false);
}

// JFIF APP0 is harmless and ubiquitous. Strip other APP/COM segments (EXIF,
// GPS, XMP, IPTC, ICC) by re-encoding; never forward metadata with a scan.
bool _jpegHasMetadata(List<int> bytes) {
  for (var i = 2; i + 1 < bytes.length; i++) {
    if (bytes[i] != 0xFF) continue;
    var marker = bytes[++i];
    while (marker == 0xFF && i + 1 < bytes.length) marker = bytes[++i];
    if (marker == 0xD9) return i + 1 != bytes.length;
    if (marker == 0xFE) return true;
    if (marker < 0xE0 || marker > 0xEF) continue;
    if (marker != 0xE0 ||
        i + 8 >= bytes.length ||
        (bytes[i + 1] << 8 | bytes[i + 2]) != 16 ||
        bytes[i + 3] != 0x4A ||
        bytes[i + 4] != 0x46 ||
        bytes[i + 5] != 0x49 ||
        bytes[i + 6] != 0x46 ||
        bytes[i + 7] != 0) {
      return true;
    }
  }
  return false;
}

String _number(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(2);

String _pdfText(String value) {
  final units = <int>[];
  for (final unit in value.codeUnits) {
    units.add((unit >> 8) & 0xFF);
    units.add(unit & 0xFF);
  }
  return '<FEFF${units.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join()}>';
}
