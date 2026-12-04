import '../pdf_reader/services/pdf_open_preflight.dart';
import 'shell_action_hub.dart';

/// The same orchestration is used in the shell and tests. No fake source paths.
/// The host's openViewer returns when the route is pushed, not when it closes.
Future<MascotActionStatus> executeMascotPdf({
  required Future<({String path, String name})?> Function() pick,
  required Future<String> Function(String path, String name) persist,
  required Future<void> Function(String path) openViewer,
  required bool Function() isCurrent,
  PdfOpenCheck Function(String path) inspect = inspectPdfForOpen,
}) async {
  try {
    if (!isCurrent()) return MascotActionStatus.cancelled;
    final selected = await pick();
    if (!isCurrent() || selected == null) return MascotActionStatus.cancelled;
    if (!inspect(selected.path).canOpen) return MascotActionStatus.failed;
    final path = await persist(selected.path, selected.name);
    if (!isCurrent()) return MascotActionStatus.cancelled;
    if (!inspect(path).canOpen) return MascotActionStatus.failed;
    await openViewer(path);
    return isCurrent()
        ? MascotActionStatus.opened
        : MascotActionStatus.cancelled;
  } catch (_) {
    return isCurrent()
        ? MascotActionStatus.failed
        : MascotActionStatus.cancelled;
  }
}
