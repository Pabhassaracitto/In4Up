import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'ocr_script.dart';
import 'ocr_study_document.dart';

/// Immutable, locally owned snapshots. A failed save never publishes a manifest
/// referring to incomplete files. No background GC may delete vocabulary sources.
class OcrStudyStore {
  OcrStudyStore({Future<Directory> Function()? documents})
    : _documents = documents ?? getApplicationDocumentsDirectory;
  static final instance = OcrStudyStore();
  final Future<Directory> Function() _documents;
  static const maxManifestBytes = 16 * 1024 * 1024;
  static const maxImageBytes = 256 * 1024 * 1024;

  Future<String> save(
    OcrStudyDocument document, {
    bool Function()? isCurrent,
    bool allowEmpty = false,
  }) async {
    if (document.content.isEmpty &&
        !(allowEmpty &&
            document.pages.every(
              (page) =>
                  page.recognitionFailed && page.imagePath?.isNotEmpty == true,
            ))) {
      throw const FormatException('Empty OCR document');
    }
    final root = Directory(p.join((await _documents()).path, 'ocr_studies'));
    await root.create(recursive: true);
    final staging = await root.createTemp('.pending-');
    var published = false;
    void checkCurrent() {
      if (isCurrent != null && !isCurrent())
        throw const OcrStudySaveCancelled();
    }

    try {
      final pages = <Map<String, Object?>>[];
      var bytes = 0;
      for (var i = 0; i < document.pages.length; i++) {
        checkCurrent();
        final page = document.pages[i];
        String? image;
        if (page.imagePath != null) {
          final source = File(page.imagePath!);
          final size = await source.length();
          if (size <= 0)
            throw FileSystemException('Empty OCR image', source.path);
          bytes += size;
          if (bytes > maxImageBytes)
            throw const FileSystemException('OCR images exceed storage budget');
          image = 'page-$i.image';
          final destination = p.join(staging.path, image);
          await source.copy(destination);
          final copiedSize = await File(destination).length();
          if (copiedSize <= 0)
            throw FileSystemException('Empty OCR image', source.path);
          bytes += copiedSize - size;
          if (bytes > maxImageBytes)
            throw const FileSystemException('OCR images exceed storage budget');
        } else if (page.pdfPath == null ||
            page.pdfIdentity == null ||
            page.pdfPath!.isEmpty ||
            page.pdfIdentity!.isEmpty ||
            page.pdfPageIndex == null ||
            page.pdfPageIndex! < 0) {
          throw const FormatException('OCR page has no durable source');
        }
        pages.add({
          'text': page.text,
          'image': image,
          'pdfPath': page.pdfPath,
          'pdfIdentity': page.pdfIdentity,
          'pdfPageIndex': page.pdfPageIndex,
          if (page.recognitionFailed) 'recognitionFailed': true,
        });
      }
      final encoded = utf8.encode(
        jsonEncode({
          'version': 1,
          'title': document.title,
          'script': document.script.name,
          'partial': document.partial,
          'plannedPages': document.plannedPages,
          'pages': pages,
        }),
      );
      if (encoded.length > maxManifestBytes)
        throw const FormatException('OCR manifest too large');
      await File(
        p.join(staging.path, OcrStudyDocument.manifestName),
      ).writeAsBytes(encoded, flush: true);
      checkCurrent();
      final destination = p.join(
        root.path,
        p.basename(staging.path).replaceFirst('.pending-', 'study-'),
      );
      await staging.rename(destination);
      published = true;
      return p.join(destination, OcrStudyDocument.manifestName);
    } finally {
      if (!published && await staging.exists())
        await staging.delete(recursive: true);
    }
  }

  Future<OcrStudyDocument> load(String path) async {
    if (!OcrStudyDocument.isManifest(path))
      throw const FormatException('Not an OCR manifest');
    final file = File(path);
    if (await file.length() > maxManifestBytes)
      throw const FormatException('OCR manifest too large');
    final raw = jsonDecode(await file.readAsString());
    if (raw is! Map<String, dynamic> ||
        raw['version'] != 1 ||
        raw['pages'] is! List ||
        raw['title'] is! String ||
        raw['script'] is! String ||
        raw['partial'] is! bool ||
        raw['plannedPages'] is! int) {
      throw const FormatException('Unsupported OCR manifest');
    }
    final entries = raw['pages'] as List;
    if (entries.isEmpty || entries.length > OcrStudyDocument.maxPages)
      throw const FormatException('Invalid OCR pages');
    final pages = <OcrStudyPage>[];
    for (final entry in entries) {
      if (entry is! Map || entry['text'] is! String)
        throw const FormatException('Invalid OCR page');
      final image = entry['image'];
      if (image != null &&
          (image is! String || !RegExp(r'^page-\d+\.image$').hasMatch(image))) {
        throw const FormatException('Invalid OCR image path');
      }
      final pdfPath = entry['pdfPath'];
      final identity = entry['pdfIdentity'];
      final page = entry['pdfPageIndex'];
      final failed = entry['recognitionFailed'];
      if (failed != null && failed is! bool) {
        throw const FormatException('Invalid OCR page status');
      }
      if (image == null &&
          (pdfPath is! String ||
              pdfPath.isEmpty ||
              identity is! String ||
              identity.isEmpty ||
              page is! int ||
              page < 0)) {
        throw const FormatException('Invalid OCR PDF anchor');
      }
      // Missing source files are NOT a corrupt draft: retain the study text.
      pages.add(
        OcrStudyPage(
          text: entry['text'] as String,
          imagePath: image == null
              ? null
              : p.join(file.parent.path, image as String),
          pdfPath: pdfPath as String?,
          pdfIdentity: identity as String?,
          pdfPageIndex: page as int?,
          recognitionFailed: failed == true,
        ),
      );
    }
    return OcrStudyDocument(
      title: raw['title'] as String,
      pages: pages,
      script: ocrScriptFromName(raw['script'] as String),
      partial: raw['partial'] as bool,
      plannedPages: raw['plannedPages'] as int,
    );
  }
}

class OcrStudySaveCancelled implements Exception {
  const OcrStudySaveCancelled();
}
