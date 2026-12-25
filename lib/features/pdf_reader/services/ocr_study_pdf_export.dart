// PDF-STUDY-EXPORT-001 · xuất PDF ảnh từ tài liệu OCR đã lưu (THƯ-41).
//
// Nguồn: `OcrStudyStore.load(manifest)` (hợp đồng THƯ-40/#393). Mỗi trang được đọc,
// nhúng vào PDF rồi bỏ khỏi RAM trước khi sang trang kế. Trang thiếu ảnh, ảnh hỏng
// hoặc định dạng không đọc được ⇒ BỎ QUA và báo số, không tạo trang trắng, không
// tự điền chữ. Tệp PDF này là ẢNH: không có chữ chọn được.
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../ocr/ocr_study_document.dart';
import '../../ocr/ocr_study_store.dart';
import 'pdf_image_pages.dart';
import 'pdf_snapshot_pdf_writer.dart';

/// Trần kích thước một ảnh trang đọc vào RAM. Vượt trần ⇒ bỏ qua trang đó và báo.
const int kOcrPdfMaxImageBytes = 48 * 1024 * 1024;

/// Key catalog (UI dịch). Đều đã có trong `priority_ui_overrides.dart`.
const Set<String> kOcrStudyPdfSuccessKeys = <String>{'Đã xuất PDF ảnh'};

final class OcrStudyPdfOutcome {
  const OcrStudyPdfOutcome({
    required this.messageKey,
    this.pages = 0,
    this.skipped = 0,
    this.missingFromPlan = 0,
    this.filePath,
  });

  final String messageKey;

  /// Số trang đã ghi vào PDF.
  final int pages;

  /// Trang có trong tài liệu nhưng không xuất được (thiếu ảnh/hỏng/quá lớn/nguồn PDF).
  final int skipped;

  /// Trang đã định nhưng chưa có trong tài liệu (quét dở).
  final int missingFromPlan;

  /// Đường dẫn tệp đã ghi (thư mục tạm hoặc [outputDirectory]). Dùng để chia sẻ.
  final String? filePath;

  bool get isSuccess => kOcrStudyPdfSuccessKeys.contains(messageKey);

  /// Đủ mọi trang đã định và không bỏ trang nào.
  bool get isComplete => isSuccess && skipped == 0 && missingFromPlan == 0;
}

/// Xuất tài liệu OCR đã lưu thành PDF ảnh trong [outputDirectory] (mặc định: thư
/// mục tạm), rồi mở hộp chia sẻ nếu [share]. Không ghi đè nguồn. Không ném.
Future<OcrStudyPdfOutcome> exportOcrStudyPdf({
  required String manifestPath,
  bool share = true,
  Directory? outputDirectory,
  OcrStudyStore? store,
  void Function(int done, int total)? onProgress,
  bool Function()? isCancelled,
}) async {
  try {
    final OcrStudyDocument document =
        await (store ?? OcrStudyStore.instance).load(manifestPath);
    final total = document.pages.length;
    final missing = document.plannedPages - total;
    if (total == 0) {
      return const OcrStudyPdfOutcome(messageKey: 'Không có trang nào để xuất');
    }
    final dir = outputDirectory ?? await getTemporaryDirectory();
    final file = File(p.join(dir.path, _safeName(document.title)));
    final sink = file.openWrite();
    final writer = PdfSnapshotStreamWriter(
      write: sink.add,
      title: document.title,
      createdAt: DateTime.now(),
    );
    var cancelled = false;
    var skipped = 0;
    var finished = false;
    try {
      writer.writeHeader();
      for (var i = 0; i < total; i++) {
        if (isCancelled?.call() ?? false) {
          cancelled = true;
          break;
        }
        final ok = await _addPage(writer, document.pages[i]);
        if (!ok) skipped++;
        onProgress?.call(i + 1, total);
      }
      if (!cancelled && writer.pageCount > 0) {
        writer.finish();
        finished = true;
      }
    } finally {
      await sink.close();
      if (!finished) {
        try {
          await file.delete();
        } catch (_) {
          // Tệp dở dang trong thư mục tạm: không làm hỏng kết quả.
        }
      }
    }
    if (cancelled) {
      return const OcrStudyPdfOutcome(messageKey: 'Đã hủy xuất');
    }
    if (!finished) {
      return OcrStudyPdfOutcome(
        messageKey: 'Không xuất được tệp này',
        skipped: skipped,
        missingFromPlan: missing,
      );
    }
    if (share) {
      await shareOcrStudyPdf(file.path);
    }
    return OcrStudyPdfOutcome(
      messageKey: 'Đã xuất PDF ảnh',
      pages: writer.pageCount,
      skipped: skipped,
      missingFromPlan: missing < 0 ? 0 : missing,
      filePath: file.path,
    );
  } on FormatException {
    return const OcrStudyPdfOutcome(messageKey: 'Không tìm thấy bản quét đã lưu.');
  } on FileSystemException {
    return const OcrStudyPdfOutcome(messageKey: 'Không xuất được tệp này');
  } catch (_) {
    return const OcrStudyPdfOutcome(messageKey: 'Không xuất được tệp này');
  }
}

/// Mở hộp chia sẻ hệ thống (Drive/Files/...) cho tệp đã xuất. Người dùng chọn đích.
Future<void> shareOcrStudyPdf(String path) async {
  await SharePlus.instance.share(ShareParams(files: [XFile(path)]));
}

/// Đọc một trang, trả `true` nếu đã ghi vào PDF. Mọi lỗi của trang ⇒ `false`.
Future<bool> _addPage(PdfSnapshotStreamWriter writer, OcrStudyPage page) async {
  final path = page.imagePath;
  // Trang nguồn PDF cần mở tệp PDF gốc để render: chưa hỗ trợ trong lát này.
  if (path == null) return false;
  try {
    final source = File(path);
    if (!await source.exists()) return false;
    final size = await source.length();
    if (size <= 0 || size > kOcrPdfMaxImageBytes) return false;
    final bytes = await source.readAsBytes();
    final image = pdfImagePageFromBytes(bytes);
    if (image == null) return false;
    writer.addImagePage(image);
    return true;
  } catch (_) {
    return false;
  }
}

String _safeName(String title) {
  final base = title.trim().isEmpty ? 'ocr' : title.trim();
  final cleaned = base.replaceAll(RegExp(r'[/\\:*?"<>|\x00-\x1F]'), '_');
  return '$cleaned.in4up-ocr.pdf';
}
