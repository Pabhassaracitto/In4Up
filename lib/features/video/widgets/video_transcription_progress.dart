import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/core/theme/app_colors.dart';
import 'package:in4up/core/theme/app_radius.dart';
import 'package:in4up/core/theme/app_spacing.dart';
import 'package:in4up/core/theme/surface_tone.dart';

import '../../media_tools/models/media_export_models.dart';
import '../../media_tools/services/media_ffmpeg_engine.dart';
import '../services/video_transcription_controller.dart';
import '../services/video_transcription_job.dart';

/// Maps job failures to the existing reviewed UI messages. Rendering goes
/// through [BuildContext.uiText], so a non-Vietnamese locale never leaks these
/// source strings.
String videoTranscriptionErrorMessage(Object? error) {
  if (error is VideoTranscriptionException) {
    switch (error.kind) {
      case VideoTranscriptionError.modelMissing:
        return 'Chưa có model';
      case VideoTranscriptionError.modelLanguage:
        return 'Model này chỉ nhận tiếng Anh. Hãy chọn English hoặc model đa ngữ.';
      case VideoTranscriptionError.inputUnreadable:
        return 'Không đọc được file nguồn';
      case VideoTranscriptionError.sourceChanged:
        return 'Video đã thay đổi trong khi tạo lời. Hãy thử lại.';
      case VideoTranscriptionError.noSpace:
        return 'Không đủ dung lượng trống';
      case VideoTranscriptionError.empty:
        return 'Không nhận diện được lời nói';
      case VideoTranscriptionError.cancelled:
        return 'Đang hủy...';
      case VideoTranscriptionError.failed:
        return 'Whisper không nhận diện được — kiểm tra model trong Cài đặt → AI Model';
    }
  }
  if (error is MediaExportException) {
    switch (error.kind) {
      case MediaExportErrorKind.noAudioTrack:
        return 'File nguồn không có âm thanh';
      case MediaExportErrorKind.inputUnreadable:
        return 'Không đọc được file nguồn';
      case MediaExportErrorKind.noSpace:
        return 'Không đủ dung lượng trống';
      case MediaExportErrorKind.ffmpegMissing:
        return 'Không tìm thấy FFmpeg';
      default:
        return 'Thất bại';
    }
  }
  return 'Thất bại';
}

/// Compact, non-modal progress UI for one [VideoTranscriptionController].
///
/// It is intended to be placed in a `Positioned` child of the player body (or
/// an overlay entry), never in a modal route. The rest of the video remains
/// interactive. All labels reuse existing reviewed translation keys.
class VideoTranscriptionProgressPanel extends StatelessWidget {
  const VideoTranscriptionProgressPanel({
    super.key,
    required this.controller,
    this.onOpenModels,
    this.onClosed,
  });

  final VideoTranscriptionController controller;
  final VoidCallback? onOpenModels;
  final VoidCallback? onClosed;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          if (!controller.isStarted || controller.isClosed) {
            return const SizedBox.shrink();
          }
          if (!controller.isVisible) return _buildReopenButton(context);
          return _buildPanel(context);
        },
      );

  Widget _buildReopenButton(BuildContext context) {
    final label = context.uiText('Xem tiến độ');
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: controller.show,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: Container(
          constraints: const BoxConstraints(
            minWidth: AppSpacing.minTouchTarget,
            minHeight: AppSpacing.minTouchTarget,
          ),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          decoration: BoxDecoration(
            color: AppSurfaceTone.modal,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.subtitles_outlined,
                  size: 20, color: AppColors.textPrimary),
              const SizedBox(width: AppSpacing.xs),
              Text(label,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                  )),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPanel(BuildContext context) {
    final state = controller.state;
    final running = controller.isRunning;
    final statusKey = _statusKey(state);
    final actions = <Widget>[];

    if (running) {
      actions.add(_textAction(
        context,
        'Hủy',
        controller.isCancelling ? null : controller.cancel,
      ));
    } else if (controller.canApply) {
      actions.add(_textAction(context, 'Đóng', controller.dismiss));
      actions.add(_filledAction(context, 'Áp dụng', controller.apply));
    } else {
      if (controller.isModelMissing && onOpenModels != null) {
        actions.add(_textAction(context, 'Mở Quản lý Model AI', onOpenModels));
      }
      actions.add(_textAction(
        context,
        'Đóng',
        onClosed ?? controller.dismiss,
      ));
    }

    return Semantics(
      container: true,
      label: context.uiText('Tạo lời'),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppSurfaceTone.modal,
          borderRadius: AppRadius.cardBorder,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 360),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.uiText('Tạo lời'),
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Semantics(
                      button: true,
                      label: context.uiText('Ẩn'),
                      child: IconButton(
                        tooltip: context.uiText('Ẩn'),
                        onPressed: controller.hide,
                        icon: const Icon(Icons.keyboard_arrow_up_rounded),
                        color: AppColors.textPrimary,
                        constraints: const BoxConstraints(
                          minWidth: AppSpacing.minTouchTarget,
                          minHeight: AppSpacing.minTouchTarget,
                        ),
                      ),
                    ),
                  ],
                ),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    context.uiText(statusKey),
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 14,
                      height: 1.4,
                    ),
                  ),
                ),
                if (running) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Semantics(
                    label: context.uiText('Tiến độ'),
                    value: _progressSemanticsValue(),
                    child: LinearProgressIndicator(value: _progressValue()),
                  ),
                ],
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    children: actions,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _statusKey(VideoTranscriptionState state) {
    if (controller.isCancelling) return 'Đang hủy...';
    switch (state) {
      case VideoTranscriptionState.completed:
        return 'Đã hoàn tất';
      case VideoTranscriptionState.failed:
        return videoTranscriptionErrorMessage(controller.error);
      case VideoTranscriptionState.cancelled:
        return 'Đã hủy';
      case VideoTranscriptionState.idle:
      case VideoTranscriptionState.running:
      case VideoTranscriptionState.cancelling:
      case VideoTranscriptionState.closed:
        switch (controller.phase) {
          case VideoTranscriptionPhase.preparing:
            return 'Đang chuẩn bị...';
          case VideoTranscriptionPhase.extracting:
            return 'Đang tạo file âm thanh…';
          case VideoTranscriptionPhase.transcribing:
            return 'Đang nhận diện giọng nói…';
        }
    }
  }

  double? _progressValue() {
    if (controller.isCancelling) return null;
    final value = controller.fraction;
    if (value == null) return null;
    return value.clamp(0.0, 1.0).toDouble();
  }

  String? _progressSemanticsValue() {
    final value = _progressValue();
    if (value == null) return null;
    return '${(value * 100).round()}%';
  }

  Widget _textAction(
    BuildContext context,
    String key,
    VoidCallback? onPressed,
  ) =>
      TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          minimumSize: const Size(AppSpacing.minTouchTarget,
              AppSpacing.minTouchTarget),
        ),
        child: Text(context.uiText(key)),
      );

  Widget _filledAction(
    BuildContext context,
    String key,
    VoidCallback? onPressed,
  ) =>
      FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          minimumSize: const Size(AppSpacing.minTouchTarget,
              AppSpacing.minTouchTarget),
        ),
        child: Text(context.uiText(key)),
      );
}
