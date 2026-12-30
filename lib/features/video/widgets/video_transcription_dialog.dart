import 'dart:async';

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/screens/settings/stt_model_settings_screen.dart';
import 'package:in4up_stt/models/stt_model_info.dart';

import '../models/video_info.dart';
import '../services/subtitle_parser.dart';
import '../services/video_transcription_controller.dart';
import '../services/video_transcription_job.dart';
import 'video_transcription_progress.dart';

/// Language/model choices for an offline video transcription attempt.
class VideoTranscriptionOptions {
  const VideoTranscriptionOptions(this.language, this.model);

  final String language;
  final WhisperModelLevel? model;
}

/// Shows only the explicit, offline options dialog. It does not start a job,
/// download a model, or change the STT engine.
Future<VideoTranscriptionOptions?> showVideoTranscriptionOptions(
  BuildContext context,
) async {
  var language = 'auto';
  WhisperModelLevel? model;
  return showDialog<VideoTranscriptionOptions>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialogState) => AlertDialog(
        title: Text(dialogContext.uiText('Tạo lời')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(dialogContext.uiText(
                'Tạo lời offline bằng model Whisper đã cài. Lời tự động có thể sai; video và phụ đề gốc không thay đổi.',
              )),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: language,
                decoration: InputDecoration(
                  labelText: dialogContext.uiText('Ngôn ngữ nhận diện'),
                ),
                items: [
                  DropdownMenuItem(
                    value: 'auto',
                    child: Text(dialogContext.uiText('Tự động')),
                  ),
                  for (final entry in const {
                    'vi': 'Tiếng Việt', 'en': 'English', 'zh': '中文',
                    'hi': 'हिन्दी', 'si': 'සිංහල', 'ja': '日本語',
                    'th': 'ไทย', 'my': 'မြန်မာ', 'ko': '한국어',
                    'fr': 'Français', 'de': 'Deutsch', 'es': 'Español',
                  }.entries)
                    DropdownMenuItem(
                      value: entry.key,
                      child: Text(entry.value),
                    ),
                ],
                onChanged: (value) =>
                    setDialogState(() => language = value ?? 'auto'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: model?.name ?? 'auto',
                decoration: InputDecoration(
                  labelText: dialogContext.uiText('Chọn model'),
                ),
                items: [
                  DropdownMenuItem(
                    value: 'auto',
                    child: Text(dialogContext.uiText('Tự động')),
                  ),
                  for (final level in WhisperModelLevel.values)
                    DropdownMenuItem(
                      value: level.name,
                      child: Text(level.displayLabel),
                    ),
                ],
                onChanged: (value) => setDialogState(() {
                  model = value == null || value == 'auto'
                      ? null
                      : WhisperModelLevel.values.firstWhere(
                          (level) => level.name == value);
                }),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(dialogContext.uiText('Hủy')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
                dialogContext, VideoTranscriptionOptions(language, model)),
            child: Text(dialogContext.uiText('Bắt đầu')),
          ),
        ],
      ),
    ),
  );
}

/// Compatibility entry point for callers that want the complete flow.
///
/// Unlike the old implementation, the running job is **not** hosted by a
/// modal route. The progress card is an OverlayEntry with no barrier, so the
/// underlying screen remains interactive. The owner of a production player
/// can instead host [VideoTranscriptionProgressPanel] in its own body and use
/// [showVideoTranscriptionOptions] plus [VideoTranscriptionController].
Future<List<SubtitleCue>?> showVideoTranscriptionDialog(
  BuildContext context,
  VideoInfo video, {
  VideoTranscriptionJob Function()? jobFactory,
  WidgetBuilder? modelManagerBuilder,
}) async {
  final selected = await showVideoTranscriptionOptions(context);
  if (selected == null || !context.mounted) return null;

  final controller = VideoTranscriptionController(jobFactory: jobFactory);
  final overlay = Overlay.maybeOf(context);
  if (overlay == null) {
    controller.dispose();
    return null;
  }
  var openModels = false;
  var entryRemoved = false;
  late final OverlayEntry entry;

  void removeEntry() {
    if (entryRemoved) return;
    entryRemoved = true;
    if (entry.mounted) entry.remove();
  }

  void onControllerChanged() {
    if (controller.isClosed) removeEntry();
  }

  controller.addListener(onControllerChanged);
  entry = OverlayEntry(
    builder: (entryContext) {
      final topInset = MediaQuery.maybeOf(entryContext)?.padding.top ?? 0;
      return Positioned(
        top: topInset + 8,
        left: 8,
        right: 8,
        child: Material(
          // Overlay entries are above the route's Scaffold. Provide the
          // Material ancestor required by InkWell/buttons without adding a
          // modal barrier or changing the non-modal hit-test behavior.
          type: MaterialType.transparency,
          child: _VideoTranscriptionOverlaySession(
            controller: controller,
            onOpenModels: () {
              openModels = true;
              controller.dismiss();
            },
          ),
        ),
      );
    },
  );
  overlay.insert(entry);

  if (!controller.start(
    video,
    language: selected.language,
    model: selected.model,
  )) {
    controller.dismiss();
  }

  final result = await controller.result;
  removeEntry();
  if (!controller.isDisposed) {
    controller.removeListener(onControllerChanged);
    // The overlay's ListenableBuilder removes its listener during the next
    // frame. Do not dispose the notifier while that listener is still attached.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!controller.isDisposed) controller.dispose();
    });
  }

  if (openModels && context.mounted) {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: modelManagerBuilder ?? (_) => const SttModelSettingsScreen(),
    ));
  }
  return result?.cues;
}

/// Keeps the controller alive for the lifetime of its non-modal overlay. If
/// the whole overlay is torn down while work is running, disposal cancels the
/// job and completes the waiter with no result.
class _VideoTranscriptionOverlaySession extends StatefulWidget {
  const _VideoTranscriptionOverlaySession({
    required this.controller,
    required this.onOpenModels,
  });

  final VideoTranscriptionController controller;
  final VoidCallback onOpenModels;

  @override
  State<_VideoTranscriptionOverlaySession> createState() =>
      _VideoTranscriptionOverlaySessionState();
}

class _VideoTranscriptionOverlaySessionState
    extends State<_VideoTranscriptionOverlaySession> {
  @override
  Widget build(BuildContext context) => VideoTranscriptionProgressPanel(
        controller: widget.controller,
        onOpenModels: widget.onOpenModels,
      );

  @override
  void dispose() {
    widget.controller.shutdown();
    super.dispose();
  }
}
