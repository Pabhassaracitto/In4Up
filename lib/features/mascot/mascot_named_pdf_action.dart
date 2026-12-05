import '../../screens/read_mode/models/recent_file.dart';
import '../pdf_reader/services/pdf_open_preflight.dart';
import 'mascot_pdf_request.dart';
import 'shell_action_hub.dart';

String _titleKey(String value) => value
    .trim()
    .toLowerCase()
    .replaceFirst(RegExp(r'\.pdf$'), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// An exact unique title may open directly. All partial or duplicate matches
/// require a human selection of an actual candidate object, not a model path.
Future<MascotActionStatus> executeMascotNamedPdf({
  required MascotPdfRequest request,
  required Future<List<RecentFile>> Function() loadRecentFiles,
  required Future<RecentFile?> Function(List<RecentFile> candidates) choose,
  required Future<int> Function(String path) loadPageCount,
  required Future<void> Function(RecentFile file, int? pageIndex) openViewer,
  required bool Function() isCurrent,
  PdfOpenCheck Function(String path) inspect = inspectPdfForOpen,
}) async {
  try {
    if (!isCurrent()) return MascotActionStatus.cancelled;
    if (!request.isValid || _titleKey(request.title).isEmpty)
      return MascotActionStatus.unsupported;
    final files = await loadRecentFiles();
    if (!isCurrent()) return MascotActionStatus.cancelled;
    final query = _titleKey(request.title);
    final pdfs = files
        .where((file) => file.type == RecentFileType.localPdf)
        .toList();
    final exact = pdfs.where((file) => _titleKey(file.title) == query).toList();
    final candidates = exact.isNotEmpty
        ? exact
        : pdfs.where((file) => _titleKey(file.title).contains(query)).toList();
    if (candidates.isEmpty) return MascotActionStatus.unsupported;
    final RecentFile selected;
    if (exact.length == 1) {
      selected = exact.single;
    } else {
      final chosen = await choose(List.unmodifiable(candidates));
      if (!isCurrent() || chosen == null) return MascotActionStatus.cancelled;
      if (!candidates.any((candidate) => identical(candidate, chosen))) {
        return MascotActionStatus.unsupported;
      }
      selected = chosen;
    }
    final path = selected.localPath;
    if (path == null || !inspect(path).canOpen)
      return MascotActionStatus.failed;
    final page = request.pageNumber;
    if (page != null) {
      final count = await loadPageCount(path);
      if (!isCurrent()) return MascotActionStatus.cancelled;
      if (count < 1 || page > count) return MascotActionStatus.failed;
    }
    if (!isCurrent()) return MascotActionStatus.cancelled;
    // A file can disappear while the native count/choice UI is in flight.
    if (!inspect(path).canOpen) return MascotActionStatus.failed;
    await openViewer(selected, page == null ? null : page - 1);
    return isCurrent()
        ? MascotActionStatus.opened
        : MascotActionStatus.cancelled;
  } catch (_) {
    return isCurrent()
        ? MascotActionStatus.failed
        : MascotActionStatus.cancelled;
  }
}
