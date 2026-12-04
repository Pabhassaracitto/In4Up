import 'dart:io';

import '../../core/language/localized_material.dart';
import '../pdf_reader/pdf_reader_screen.dart';
import '../pdf_reader/services/pdf_file_identity.dart';
import 'ocr_study_document.dart';

Future<void> openOcrPageSource(BuildContext context, OcrStudyPage page) async {
  final image = page.imagePath;
  if (image != null && await File(image).exists()) {
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: InteractiveViewer(child: Image.file(File(image))),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(context.uiText('Đóng')),
              ),
            ],
          ),
        ),
      ),
    );
    return;
  }
  final pdf = page.pdfPath;
  if (pdf != null) {
    // resolve() normally caches stats for a reading session. Evidence validation
    // must re-stat: the original path may now contain an entirely different PDF.
    PdfFileIdentity.forget(pdf);
    final identity = await PdfFileIdentity.resolve(pdf);
    if (!context.mounted) return;
    if (identity.hasStat && identity.primaryKey == page.pdfIdentity) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PdfReaderScreen(
            pdfPath: pdf,
            initialPageIndex: page.pdfPageIndex,
          ),
        ),
      );
      return;
    }
  }
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        context.uiText('Nguồn đã mất hoặc thay đổi. Bản sửa vẫn được giữ.'),
      ),
    ),
  );
}
