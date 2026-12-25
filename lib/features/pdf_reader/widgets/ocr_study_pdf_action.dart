// PDF-STUDY-EXPORT-001 · nút "Xuất PDF ảnh" cho tài liệu OCR đang đọc (tab Đọc).
// Hộp thoại tiến độ có hủy; kết quả nói rõ trang bỏ qua/thiếu, không ghi đè nguồn.
// Chỉ import `localized_material` (đã re-export material trừ `Text`, và có shim
// `Text` dịch theo locale) — KHÔNG import thêm `flutter/material.dart` để tránh
// xung đột tên `Text` (lỗi biên dịch đã gặp ở CI, run 51766470352).
import 'package:in4up/core/language/localized_material.dart';

import '../services/ocr_study_pdf_export.dart';

/// Chạy xuất cho [manifestPath], hiện tiến độ, rồi mở chia sẻ khi xong.
Future<void> runOcrStudyPdfExport(BuildContext context, String manifestPath) async {
  final state = ValueNotifier<_PdfRunState>(const _PdfRunState());
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  showAppGlassDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => AlertDialog(
      title: Text(dialogContext.uiText('Xuất PDF ảnh')),
      content: ValueListenableBuilder<_PdfRunState>(
        valueListenable: state,
        builder: (_, s, __) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LinearProgressIndicator(
              value: s.total > 0 ? s.done / s.total : null,
            ),
            const SizedBox(height: 8),
            Text(
              s.total > 0
                  ? '${dialogContext.uiText('Đang xuất trang')} ${s.done}/${s.total}'
                  : dialogContext.uiText('Đang xuất PDF ảnh'),
            ),
          ],
        ),
      ),
      actions: [
        ValueListenableBuilder<_PdfRunState>(
          valueListenable: state,
          builder: (_, s, __) => TextButton(
            onPressed: s.cancelRequested
                ? null
                : () => state.value = s.copyWith(cancelRequested: true),
            child: Text(
              dialogContext.uiText(
                state.value.cancelRequested ? 'Đang hủy…' : 'Hủy xuất',
              ),
            ),
          ),
        ),
      ],
    ),
  );

  final outcome = await exportOcrStudyPdf(
    manifestPath: manifestPath,
    share: false,
    onProgress: (done, total) =>
        state.value = state.value.copyWith(done: done, total: total),
    isCancelled: () => state.value.cancelRequested,
  );
  navigator.pop();
  state.dispose();
  if (!context.mounted) return;

  final text = StringBuffer(context.uiText(outcome.messageKey));
  if (outcome.pages > 0) text.write(' · ${outcome.pages}');
  if (outcome.skipped > 0) {
    text.write(' · ${context.uiText('Bỏ qua trang')} ${outcome.skipped}');
  }
  if (outcome.missingFromPlan > 0) {
    text.write(
      ' · ${context.uiText('Thiếu trang chưa quét')} ${outcome.missingFromPlan}',
    );
  }
  messenger.showSnackBar(SnackBar(content: Text(text.toString())));
  final path = outcome.filePath;
  if (outcome.isSuccess && path != null) {
    await shareOcrStudyPdf(path);
  }
}

final class _PdfRunState {
  const _PdfRunState({
    this.done = 0,
    this.total = 0,
    this.cancelRequested = false,
  });

  final int done;
  final int total;
  final bool cancelRequested;

  _PdfRunState copyWith({int? done, int? total, bool? cancelRequested}) =>
      _PdfRunState(
        done: done ?? this.done,
        total: total ?? this.total,
        cancelRequested: cancelRequested ?? this.cancelRequested,
      );
}
