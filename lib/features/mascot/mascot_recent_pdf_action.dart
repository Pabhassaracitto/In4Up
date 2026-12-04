import '../../screens/read_mode/models/recent_file.dart';
import '../pdf_reader/services/pdf_open_preflight.dart';
import 'shell_action_hub.dart';

/// Reopens the newest recorded local PDF, not the newest *available* PDF.
/// A missing/corrupt newest file must never silently select a different book.
/// The viewer keeps ownership of identity/bookmark restoration; no line number
/// from RecentFile is interpreted as a PDF page.
Future<MascotActionStatus> executeMascotRecentPdf({
  required Future<List<RecentFile>> Function() loadRecentFiles,
  required Future<void> Function(RecentFile file) openViewer,
  required bool Function() isCurrent,
  PdfOpenCheck Function(String path) inspect = inspectPdfForOpen,
}) async {
  try {
    if (!isCurrent()) return MascotActionStatus.cancelled;
    final all = await loadRecentFiles();
    if (!isCurrent()) return MascotActionStatus.cancelled;
    // Copy before sorting: the service may return an unmodifiable cached list.
    final pdfs =
        all.where((file) => file.type == RecentFileType.localPdf).toList()
          ..sort((a, b) => b.lastOpened.compareTo(a.lastOpened));
    if (pdfs.isEmpty) return MascotActionStatus.unsupported;
    final selected = pdfs.first;
    // Equal timestamps do not provide authority to choose between two books.
    if (pdfs
        .skip(1)
        .any(
          (file) =>
              file.lastOpened == selected.lastOpened &&
              file.localPath != selected.localPath,
        )) {
      return MascotActionStatus.unsupported;
    }
    final path = selected.localPath;
    if (path == null || path.trim().isEmpty || !inspect(path).canOpen) {
      return MascotActionStatus.failed;
    }
    if (!isCurrent()) return MascotActionStatus.cancelled;
    await openViewer(selected);
    return isCurrent()
        ? MascotActionStatus.opened
        : MascotActionStatus.cancelled;
  } catch (_) {
    return isCurrent()
        ? MascotActionStatus.failed
        : MascotActionStatus.cancelled;
  }
}
