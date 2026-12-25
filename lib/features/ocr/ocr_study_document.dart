import 'ocr_script.dart';

/// A page-level source. PDF anchors are whole-page anchors, not invented rects.
class OcrStudyPage {
  const OcrStudyPage({
    required this.text,
    this.imagePath,
    this.pdfPath,
    this.pdfIdentity,
    this.pdfPageIndex,
    this.recognitionFailed = false,
  });

  final String text;
  final String? imagePath;
  final String? pdfPath;
  final String? pdfIdentity;
  final int? pdfPageIndex;
  final bool recognitionFailed;

  OcrStudyPage withText(String value) => OcrStudyPage(
    text: value,
    imagePath: imagePath,
    pdfPath: pdfPath,
    pdfIdentity: pdfIdentity,
    pdfPageIndex: pdfPageIndex,
    recognitionFailed:
        recognitionFailed && (value.trim().isEmpty || value == text),
  );
}

class OcrStudyDocument {
  OcrStudyDocument({
    required this.title,
    required List<OcrStudyPage> pages,
    this.script = OcrScript.latin,
    this.partial = false,
    int? plannedPages,
  }) : pages = List.unmodifiable(pages),
       plannedPages = plannedPages ?? pages.length {
    if (pages.isEmpty ||
        pages.length > maxPages ||
        this.plannedPages < pages.length) {
      throw const FormatException('Invalid OCR page count');
    }
  }

  final String title;
  final List<OcrStudyPage> pages;
  final OcrScript script;
  final bool partial;
  final int plannedPages;
  bool get isPartial =>
      partial ||
      plannedPages > pages.length ||
      pages.any((page) => page.recognitionFailed);
  String get content => pages
      .map((page) => page.text.trim())
      .where((text) => text.isNotEmpty)
      .join('\n\n');

  static const maxPages = 1000;
  static const manifestName = 'study.i4u-ocr.json';
  static bool isManifest(String path) => path.endsWith('.i4u-ocr.json');
  static String pageRef(String path, int page) => '$path#ocr-page=$page';
  static ({String path, int? page}) parseRef(String ref) {
    final marker = ref.lastIndexOf('#ocr-page=');
    if (marker < 0) return (path: ref, page: null);
    final page = int.tryParse(ref.substring(marker + 10));
    if (page == null || page < 0)
      throw const FormatException('Invalid OCR page ref');
    return (path: ref.substring(0, marker), page: page);
  }
}
