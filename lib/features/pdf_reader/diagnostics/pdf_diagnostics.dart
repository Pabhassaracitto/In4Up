import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Opt-in diagnostic builds only. No document content, paths, network or disk.
/// Captures Flutter framework errors, not native crashes or graphics failures.
class PdfDiagnostics {
  PdfDiagnostics._();

  static const bool _buildEnabled = bool.fromEnvironment('PDF_DIAGNOSTICS');
  static bool _enabled = false;
  static int _readers = 0;
  static final ValueNotifier<String?> message = ValueNotifier<String?>(null);

  static bool get enabled => _enabled;

  static void install({@visibleForTesting bool? enabledForTest}) {
    _enabled = enabledForTest ?? _buildEnabled;
    if (!_enabled) return;
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      previous?.call(details);
      if (_readers == 0) return;
      // Only static source-code locations; exception messages may contain PDF
      // text, filenames, paths, credentials or personal data and are excluded.
      final stack = details.stack?.toString() ?? '';
      final locations = RegExp(r'package:in4up/[a-zA-Z0-9_/]+\.dart:\d+:\d+')
          .allMatches(stack)
          .map((m) => m.group(0)!)
          .toSet()
          .take(6)
          .join('\n');
      final text = 'Loại lỗi: ${details.exception.runtimeType}\n'
          '${locations.isEmpty ? 'Không có vị trí mã ứng dụng.' : locations}';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_readers > 0) message.value = text;
      });
    };
  }

  static void enterReader() {
    if (!_enabled) return;
    _readers++;
    message.value = null;
  }

  static void leaveReader() {
    if (!_enabled) return;
    if (_readers > 0) _readers--;
    if (_readers == 0) message.value = null;
  }
}

/// Above the navigator so a failed reader build cannot hide its own report.
class PdfDiagnosticOverlay extends StatelessWidget {
  const PdfDiagnosticOverlay({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!PdfDiagnostics.enabled) return child;
    return Stack(children: [
      Positioned.fill(child: child),
      ValueListenableBuilder<String?>(
        valueListenable: PdfDiagnostics.message,
        builder: (context, text, _) {
          if (text == null) return const SizedBox.shrink();
          return Positioned(
            top: MediaQuery.paddingOf(context).top + 8,
            left: 12,
            right: 12,
            child: Material(
              color: AppColors.ivory,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('Chẩn đoán PDF — hãy chụp ảnh bảng này',
                      style: TextStyle(color: AppColors.bgBase, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  SelectableText(text, style: const TextStyle(color: AppColors.bgBase, fontSize: 12)),
                  TextButton(
                    onPressed: () => PdfDiagnostics.message.value = null,
                    child: const Text('Đóng thông báo'),
                  ),
                ]),
              ),
            ),
          );
        },
      ),
    ]);
  }
}
