// lib/features/pdf_reader/widgets/pdf_tts_bar.dart
//
// Thanh đọc to. Hai lỗi cũ của nó:
//   • nút ⏭/⏮ trang là NÚT GIẢ (onTap chỉ gọi callback + haptic, không làm gì);
//   • Play đọc nguyên trang một khối → không highlight, không dừng giữa câu,
//     không tự lật trang, không resume.
// Giờ: đọc THEO CÂU, câu đang đọc được tô sáng bởi PdfWordOverlay, tới cuối
// trang thì tự sang trang kế (tắt được), và Pause/Resume thật.
// localized_material EXPORT material (chỉ hide `Text` để thay bằng shim dịch
// nhãn) — import thẳng material ở đây sẽ làm `Text` thành ambiguous và còn bỏ
// qua catalog, nên chỉ import shim.
import 'dart:async';

import 'package:in4up/features/tts/widgets/reader_voice_tile.dart';
import 'package:in4up/features/tts/reader_voice_preference.dart';

import 'package:flutter/services.dart';
import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/surface_tone.dart';
import 'package:in4up/utils/system_insets.dart';

import '../../mascot/mascot_bubble_visibility.dart';
import '../../mascot/lipsync/services/mascot_lip_sync_settings.dart';
import '../../ocr/ocr_service.dart';
import '../pdf_reader_controller.dart';
import '../services/reader_speed.dart';
import 'pdf_ocr_sheet.dart';
import '../../../core/theme/tab_palette.dart';

/// Giá trị cho `LinearProgressIndicator` của thanh đọc to (PDF-SPEECH-AUDIT-001,
/// triệu chứng 1 — Owner 1.40.7+52: "đường thẳng cứ chạy ánh sáng xanh liên tục
/// như đang tải mãi; chỉ khi bấm phát âm thanh thì nó mới ngưng load").
///
/// `null` ở `LinearProgressIndicator` = indeterminate: đoạn sáng quét đi quét
/// lại vô hạn. Trước đây idle cũng rơi vào `null` (điều kiện cũ chỉ cho giá trị
/// khi `active && totalCues > 0`) ⇒ chưa bấm gì, đường tiến độ đã "đang tải"
/// mãi mãi. Hợp đồng mới:
///  - chưa mở phiên (`!active`) → `0.0` determinate (rỗng, đứng yên);
///  - phiên đang nạp mà chưa trích được câu nào (`totalCues == 0`) → `null`
///    (indeterminate hợp lệ trong chốc lát; `extractSentences` đã có timeout
///    12s nên không quay vô hạn được nữa);
///  - đang phát/tạm dừng → phân số `(readingCueIndex + 1) / totalCues`,
///    kẹp trong [0, 1].
double? pdfTtsProgressValue({
  required bool active,
  required int totalCues,
  required int readingCueIndex,
}) {
  if (!active) return 0.0;
  if (totalCues <= 0) return null;
  final value = (readingCueIndex + 1) / totalCues;
  if (value < 0) return 0.0;
  if (value > 1) return 1.0;
  return value;
}

class PdfTtsBar extends StatelessWidget {
  final PdfReaderController controller;
  final VoidCallback? onUserInteraction;
  final bool showWordlistPanel;
  final VoidCallback? onToggleWordlist;

  /// SAFE-EDGE-001 — [insetBottom]: thanh tự chừa vùng thanh điều hướng hệ
  /// thống hay không.
  ///
  /// Dock ở `pdf_reader_screen.dart` đã bọc `BottomSafeArea` (SAFE-INSET-001);
  /// thanh cộng thêm `padding.bottom` lần nữa là **cộng đúp** ⇒ một dải trống
  /// đúng bằng chiều cao gesture bar dưới thanh TTS, đẩy nội dung đọc lên.
  /// Mặc định `true` giữ nguyên hành vi cho nơi dùng thanh này độc lập (không
  /// có SafeArea bọc ngoài), dock truyền `false`.
  final bool insetBottom;

  const PdfTtsBar({
    super.key,
    required this.controller,
    this.onUserInteraction,
    this.showWordlistPanel = false,
    this.onToggleWordlist,
    this.insetBottom = true,
  });

  @override
  Widget build(BuildContext context) {
    final playing = controller.ttsState == PdfTtsState.playing;
    final paused = controller.ttsState == PdfTtsState.paused;
    final loading = controller.ttsState == PdfTtsState.loading;
    final active = controller.isReadingActive;
    final compactWidth = MediaQuery.sizeOf(context).width < 400;

    return Container(
      padding: EdgeInsets.only(
        left: 12,
        right: 12,
        top: 8,
        // SAFE-EDGE-001: chỉ cộng inset hệ thống khi KHÔNG có `BottomSafeArea`
        // bọc ngoài (dock PDF đã bọc) — nếu không sẽ cộng đúp và hở một dải
        // đúng bằng chiều cao thanh điều hướng.
        bottom: (insetBottom ? systemBottomInset(context) : 0) + 8,
      ),
      decoration: BoxDecoration(
        color: AppSurfaceTone.elevated,
        border: Border(
          top: BorderSide(color: AppColors.borderSubtle),
        ),
      ),
      child: Row(
        children: [
          // Nút mở/bấm bảng từ vựng — đặt ở đầu hàng để không chồng chéo
          // với nút tốc độ đọc ở cuối thanh (issue UI Overlap).
          if (showWordlistPanel && onToggleWordlist != null) ...[
            _BarBtn(
              icon: showWordlistPanel
                  ? Icons.view_sidebar_rounded
                  : Icons.view_sidebar_outlined,
              tooltip: context.uiText(
                showWordlistPanel ? 'Ẩn bảng từ vựng' : 'Hiện bảng từ vựng',
              ),
              onTap: () {
                onUserInteraction?.call();
                HapticFeedback.lightImpact();
                onToggleWordlist!.call();
              },
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (active) const ReaderPlaybackLabel(TtsReader.pdf),
                Text(_statusLabel(context, playing, paused, active),
                    style: TextStyle(color: Colors.grey[400], fontSize: 11)),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    // PDF-SPEECH-AUDIT-001: idle phải là 0.0 determinate chứ
                    // không phải null (null = quét sáng vô hạn như đang tải).
                    value: pdfTtsProgressValue(
                      active: active,
                      totalCues: controller.totalCues,
                      readingCueIndex: controller.readingCueIndex,
                    ),
                    minHeight: 3,
                    backgroundColor: Colors.white12,
                    valueColor:
                        AlwaysStoppedAnimation(TabPalette.read.color),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          // OCR (ADR-0009 · KANBAN OCR-001 + PLAN-035 · PDF-OCR-002): trang
          // scan không có text layer thì extract-by-code chịu chết — nút quét
          // ngay tại chỗ thông báo "Trang này là ảnh, không có chữ để đọc".
          // Bấm mở sheet chọn phạm vi: trang hiện tại (mặc định, nhanh như
          // cũ) / khoảng trang / toàn bộ tài liệu.
          // Ẩn khi trang CÓ chữ (không bày nút thừa — vào menu ⋮ nếu cần) và
          // khi ML Kit không khả dụng (desktop/web).
          if ((controller.pageHasNoTextLayer || controller.isScannedDocument) &&
              OcrService.instance.isAvailable) ...[
            _BarBtn(
              icon: Icons.document_scanner_outlined,
              tooltip: context.uiText('Quét OCR (trang / toàn bộ)'),
              onTap: () {
                onUserInteraction?.call();
                HapticFeedback.mediumImpact();
                _openOcrSheet(context);
              },
            ),
            const SizedBox(width: 4),
          ],
          if (!compactWidth) ...[
            _BarBtn(
              icon: Icons.skip_previous_rounded,
              tooltip: context.uiText('Trang trước'),
              onTap: controller.currentPage > 0
                  ? () {
                      onUserInteraction?.call();
                      HapticFeedback.selectionClick();
                      controller.previousPage();
                    }
                  : null,
            ),
            const SizedBox(width: 4),
          ],
          _BarBtn(
            icon: Icons.undo_rounded,
            tooltip: context.uiText('Câu trước'),
            onTap: active
                ? () {
                    onUserInteraction?.call();
                    HapticFeedback.selectionClick();
                    controller.stepSentence(-1);
                  }
                : null,
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: () {
              onUserInteraction?.call();
              HapticFeedback.mediumImpact();
              controller.speakCurrentPage();
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: playing
                    ? TabPalette.read.color
                    : (paused ? AppColors.warning : TabPalette.read.color),
                boxShadow: [
                  BoxShadow(
                    color: TabPalette.read.color
                        .withValues(alpha: playing ? 0.35 : 0.2),
                    blurRadius: 12,
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: loading
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation(Colors.white),
                      ),
                    )
                  : Icon(
                      playing
                          ? Icons.pause_rounded
                          : (paused
                              ? Icons.play_arrow_rounded
                              : (active
                                  ? Icons.stop_rounded
                                  : Icons.play_arrow_rounded)),
                      color: Colors.white,
                      size: 25,
                    ),
            ),
          ),
          if (paused) ...[
            const SizedBox(width: 3),
            _BarBtn(
              key: const ValueKey('pdf-tts-stop'),
              icon: Icons.stop_rounded,
              tooltip: context.uiText('Dừng'),
              onTap: () {
                onUserInteraction?.call();
                HapticFeedback.selectionClick();
                unawaited(controller.stopReading());
              },
            ),
          ],
          const SizedBox(width: 6),
          _BarBtn(
            icon: Icons.redo_rounded,
            tooltip: context.uiText('Câu kế tiếp'),
            onTap: active
                ? () {
                    onUserInteraction?.call();
                    HapticFeedback.selectionClick();
                    controller.stepSentence(1);
                  }
                : null,
          ),
          if (!compactWidth) ...[
            const SizedBox(width: 4),
            _BarBtn(
              icon: Icons.skip_next_rounded,
              tooltip: context.uiText('Trang kế'),
              onTap: controller.currentPage < controller.totalPages - 1
                  ? () {
                      onUserInteraction?.call();
                      HapticFeedback.selectionClick();
                      controller.nextPage();
                    }
                  : null,
            ),
          ],
          const SizedBox(width: 6),
          PopupMenuButton<int>(
            icon: const Icon(Icons.tune, color: Colors.white70),
            onSelected: (value) {
              if (value == 0) {
                controller.toggleKaraoke();
              } else if (value == 1) {
                controller.toggleFollow();
              } else if (value == 2) {
                MascotLipSyncSettings.instance.setReadingEnabled(
                  !MascotLipSyncSettings.instance.readingEnabled,
                );
              } else if (value == 3) {
                controller.setTtsAutoAdvance(!controller.ttsAutoAdvance);
              }
            },
            itemBuilder: (context) => [
              CheckedPopupMenuItem(value: 0,
                checked: controller.followPolicy.karaoke,
                child: Text(context.uiText('Đánh dấu câu đang đọc'))),
              CheckedPopupMenuItem(value: 1,
                checked: controller.followPolicy.autoScroll,
                child: Text(context.uiText('Tự cuộn theo câu đọc'))),
              if (compactWidth)
                CheckedPopupMenuItem(
                  value: 3,
                  checked: controller.ttsAutoAdvance,
                  child: Text(context.uiText('Tự lật trang khi đọc xong')),
                ),
              if (MascotBubbleVisibility.instance.visible)
                CheckedPopupMenuItem(
                  value: 2,
                  checked: MascotLipSyncSettings.instance.readingEnabled,
                  child: Text(context.uiText('Hiện khẩu hình Sara khi đọc')),
                ),
            ],
          ),
          // Auto-advance trang — đọc liên tục như audiobook (ở màn hẹp < 400 dp nằm trong menu tune).
          if (!compactWidth) ...[
            _BarBtn(
              icon: controller.ttsAutoAdvance
                  ? Icons.auto_awesome_motion_rounded
                  : Icons.radio_button_unchecked_rounded,
              tooltip: context.uiText('Tự lật trang khi đọc xong'),
              active: controller.ttsAutoAdvance,
              onTap: () {
                onUserInteraction?.call();
                HapticFeedback.selectionClick();
                controller.setTtsAutoAdvance(!controller.ttsAutoAdvance);
              },
            ),
            const SizedBox(width: 4),
          ],
          GestureDetector(
            onTap: () {
              onUserInteraction?.call();
              TtsSpeedPickerSheet.show(context, controller);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                context.uiText(readerSpeedLabel(controller.ttsSpeed)),
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Ghép từ các chuỗi NGUYÊN VĂN đã có trong catalog: `context.uiText` chỉ
  // khớp exact/template đã review, còn chuỗi nội suy tự do sẽ lọt tiếng Việt
  // sang locale khác (quy tắc vàng #5).
  /// Mở sheet chọn phạm vi quét OCR (PLAN-035 · PDF-OCR-002) rồi chạy batch.
  ///
  /// Trước đây nút này quét đúng MỘT trang hiện tại — sách scan phải bấm từng
  /// trang. Sheet cho chọn trang hiện tại (mặc định) / khoảng trang / toàn bộ.
  /// Kết quả vẫn đi qua preview/SỬA của OcrFlow trước khi nạp (ADR-0009).
  ///
  /// Provenance: đường PDF-bitmap KHÔNG có file ảnh nên `localPath` = null →
  /// vocab lưu từ văn bản OCR của PDF sẽ không có nút reopen (degradation
  /// trung thực). Nguồn thật của trang vẫn là PDF mà user đang mở.
  Future<void> _openOcrSheet(BuildContext context) async {
    final request = await PdfOcrSheet.show(context, controller: controller);
    if (request == null || !context.mounted) return;
    await runPdfOcrBatchFlow(
      context: context,
      controller: controller,
      request: request,
    );
  }

  String _statusLabel(
    BuildContext context,
    bool playing,
    bool paused,
    bool active,
  ) {
    if (playing || paused) {
      final cue = controller.currentCue;
      final page = (cue?.pageIndex ?? controller.currentPage) + 1;
      final parts = <String>[
        context.uiText(playing ? 'Đang đọc' : 'Tạm dừng'),
        controller.readingProgressLabel,
        '$page',
      ];
      return parts.where((p) => p.isNotEmpty).join(' · ');
    }
    if (controller.ttsLoadFailed) {
      // Nạp chữ của trang thất bại (quá hạn/lỗi loadText) — khác trang rỗng.
      // Nút Phát bấm lại sẽ thử nạp lại vì trang không bị cache rỗng
      // (PDF-SPEECH-AUDIT-001). Chuỗi đã có trong catalog, không bịa chuỗi mới.
      return context.uiText('Có lỗi khi xử lý. Vui lòng thử lại.');
    }
    if (controller.pageHasNoTextLayer || controller.isScannedDocument) {
      return context.uiText('Trang này là ảnh, không có chữ để đọc');
    }
    return context.uiText('Đọc to theo câu');
  }
}

class _BarBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final String tooltip;
  final bool active;

  const _BarBtn({
    super.key,
    required this.icon,
    required this.tooltip,
    this.onTap,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: active
                ? TabPalette.read.color.withValues(alpha: 0.18)
                : Colors.white.withValues(alpha: onTap != null ? 0.07 : 0.03),
            borderRadius: BorderRadius.circular(9),
            border: active
                ? Border.all(
                    color: TabPalette.read.color.withValues(alpha: 0.4))
                : null,
          ),
          child: Icon(
            icon,
            size: 19,
            color: onTap == null
                ? AppColors.textMuted
                : (active ? const Color(0xFF64B5F6) : Colors.white70),
          ),
        ),
      ),
    );
  }
}

/// Danh sách tốc độ đọc — giữ nguyên kiểu "chip to, bấm là được" vì thanh TTS
/// hay dùng khi đang cầm điện thoại một tay.
class TtsSpeedPickerSheet {
  static Future<void> show(BuildContext context, PdfReaderController controller) =>
      showAppGlassModalSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: AppSurfaceTone.modal,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
        builder: (_) => SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                context.uiText('Tốc độ đọc'),
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14),
              ),
              const SizedBox(height: 4),
              Text(
                context.uiText('Chậm lại để bắt kịp âm; nhanh để ôn lại bài đã quen.'),
                style: TextStyle(color: Colors.grey[500], fontSize: 11),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [0.5, 0.7, 0.9, 1.0, 1.2, 1.5, 1.75].map((speed) {
                  final selected = (controller.ttsSpeed - speed).abs() < 0.05;
                  return GestureDetector(
                    onTap: () {
                      controller.setTtsSpeed(speed);
                      Navigator.pop(context);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: selected
                            ? TabPalette.read.color
                            : Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        context.uiText('${speed}x'),
                        style: TextStyle(
                          color: selected ? Colors.white : Colors.grey,
                          fontWeight:
                              selected ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              // SAFE-EDGE-001: sheet này đã bọc `SafeArea` ⇒ không cộng
              // `padding.bottom` lần nữa (cộng đúp = dải trống dưới đáy).
              SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
}
