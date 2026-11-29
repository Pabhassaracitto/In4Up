import 'dart:async';

import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up_stt/models/stt_model_info.dart';
import 'package:in4up/screens/settings/stt_model_settings_screen.dart';

import '../../media_tools/models/media_export_models.dart';
import '../../media_tools/services/media_ffmpeg_engine.dart';
import '../models/video_info.dart';
import '../services/subtitle_parser.dart';
import '../services/video_transcription_job.dart';

/// Explicit offline-only settings. No remote fallback is used.
Future<List<SubtitleCue>?> showVideoTranscriptionDialog(
  BuildContext context,
  VideoInfo video, {
  VideoTranscriptionJob Function()? jobFactory,
  WidgetBuilder? modelManagerBuilder,
}) async {
  String language = 'auto';
  WhisperModelLevel? model;
  final selected = await showDialog<_TranscriptionOptions>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialogState) => AlertDialog(
        title: Text(dialogContext.uiText('Tạo lời')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(dialogContext.uiText('Tạo lời offline bằng model Whisper đã cài. Lời tự động có thể sai; video và phụ đề gốc không thay đổi.')),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: language,
                decoration: InputDecoration(labelText: dialogContext.uiText('Ngôn ngữ nhận diện')),
                items: [
                  DropdownMenuItem(value: 'auto', child: Text(dialogContext.uiText('Tự động'))),
                  for (final entry in const {
                    'vi': 'Tiếng Việt', 'en': 'English', 'zh': '中文',
                    'hi': 'हिन्दी', 'si': 'සිංහල', 'ja': '日本語',
                    'th': 'ไทย', 'my': 'မြန်မာ', 'ko': '한국어',
                    'fr': 'Français', 'de': 'Deutsch', 'es': 'Español',
                  }.entries)
                    DropdownMenuItem(value: entry.key, child: Text(entry.value)),
                ],
                onChanged: (value) => setDialogState(() => language = value ?? 'auto'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: model?.name ?? 'auto',
                decoration: InputDecoration(labelText: dialogContext.uiText('Chọn model')),
                items: [
                  DropdownMenuItem(value: 'auto', child: Text(dialogContext.uiText('Tự động'))),
                  for (final level in WhisperModelLevel.values)
                    DropdownMenuItem(value: level.name, child: Text(level.displayLabel)),
                ],
                onChanged: (value) => setDialogState(() {
                  model = value == null || value == 'auto' ? null
                      : WhisperModelLevel.values.firstWhere((level) => level.name == value);
                }),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(dialogContext.uiText('Hủy'))),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, _TranscriptionOptions(language, model)), child: Text(dialogContext.uiText('Bắt đầu'))),
        ],
      ),
    ),
  );
  if (selected == null || !context.mounted) return null;
  final result = await showDialog<_TranscriptionResult>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _VideoTranscriptionProgress(
      video: video, language: selected.language, model: selected.model,
      job: jobFactory?.call() ?? VideoTranscriptionJob(),
    ),
  );
  if (!context.mounted) return null;
  if (result?.openModels == true) {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: modelManagerBuilder ?? (_) => const SttModelSettingsScreen(),
    ));
    return null;
  }
  return result?.cues;
}

class _TranscriptionOptions {
  const _TranscriptionOptions(this.language, this.model);
  final String language;
  final WhisperModelLevel? model;
}

class _TranscriptionResult {
  const _TranscriptionResult({this.cues, this.openModels = false});
  final List<SubtitleCue>? cues;
  final bool openModels;
}

class _VideoTranscriptionProgress extends StatefulWidget {
  const _VideoTranscriptionProgress({required this.video, required this.language, required this.job, this.model});
  final VideoInfo video;
  final String language;
  final WhisperModelLevel? model;
  final VideoTranscriptionJob job;

  @override
  State<_VideoTranscriptionProgress> createState() => _VideoTranscriptionProgressState();
}

class _VideoTranscriptionProgressState extends State<_VideoTranscriptionProgress> {
  VideoTranscriptionJob get _job => widget.job;
  VideoTranscriptionPhase _phase = VideoTranscriptionPhase.preparing;
  double? _fraction;
  bool _running = true;
  bool _cancelling = false;
  String? _errorKey;

  @override
  void initState() {
    super.initState();
    unawaited(_run());
  }

  Future<void> _run() async {
    try {
      final cues = await _job.run(widget.video, language: widget.language, model: widget.model,
          onProgress: (phase, fraction) {
        if (!mounted || _cancelling) return;
        setState(() { _phase = phase; _fraction = fraction; });
      });
      if (!mounted) return;
      final accepted = !_cancelling;
      setState(() => _running = false);
      // PopScope observes the rebuilt canPop before the route is dismissed.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.pop(context, accepted ? _TranscriptionResult(cues: cues) : null);
      });
    } catch (error) {
      if (!mounted) return;
      if (_cancelling || error is VideoTranscriptionException &&
          error.kind == VideoTranscriptionError.cancelled) {
        setState(() => _running = false);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) Navigator.pop(context);
        });
        return;
      }
      setState(() {
        _running = false;
        _errorKey = _messageFor(error);
      });
    }
  }

  String _messageFor(Object error) {
    if (error is VideoTranscriptionException) {
      switch (error.kind) {
        case VideoTranscriptionError.modelMissing: return 'Chưa có model';
        case VideoTranscriptionError.modelLanguage: return 'Model này chỉ nhận tiếng Anh. Hãy chọn English hoặc model đa ngữ.';
        case VideoTranscriptionError.inputUnreadable: return 'Không đọc được file nguồn';
        case VideoTranscriptionError.sourceChanged: return 'Video đã thay đổi trong khi tạo lời. Hãy thử lại.';
        case VideoTranscriptionError.noSpace: return 'Không đủ dung lượng trống';
        case VideoTranscriptionError.empty: return 'Không nhận diện được lời nói';
        case VideoTranscriptionError.cancelled: return 'Đang hủy...';
        case VideoTranscriptionError.failed: return 'Whisper không nhận diện được — kiểm tra model trong Cài đặt → AI Model';
      }
    }
    if (error is MediaExportException) {
      switch (error.kind) {
        case MediaExportErrorKind.noAudioTrack: return 'File nguồn không có âm thanh';
        case MediaExportErrorKind.inputUnreadable: return 'Không đọc được file nguồn';
        case MediaExportErrorKind.noSpace: return 'Không đủ dung lượng trống';
        case MediaExportErrorKind.ffmpegMissing: return 'Không tìm thấy FFmpeg';
        default: return 'Thất bại';
      }
    }
    return 'Thất bại';
  }

  @override
  void dispose() {
    if (_running && !_cancelling) unawaited(_job.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String phaseKey;
    switch (_phase) {
      case VideoTranscriptionPhase.preparing:
        phaseKey = 'Đang chuẩn bị...';
      case VideoTranscriptionPhase.extracting:
        phaseKey = 'Đang tạo file âm thanh…';
      case VideoTranscriptionPhase.transcribing:
        phaseKey = 'Đang nhận diện giọng nói…';
    }
    return PopScope(
      canPop: !_running,
      child: AlertDialog(
        title: Text(context.uiText('Tạo lời')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(context.uiText(_errorKey ?? (_cancelling ? 'Đang hủy...' : phaseKey))),
            if (_running) ...[
              const SizedBox(height: 16),
              LinearProgressIndicator(value: _cancelling ? null : _fraction),
            ],
          ],
        ),
        actions: [
          if (!_running && _errorKey == 'Chưa có model')
            TextButton(
              onPressed: () => Navigator.pop(context, const _TranscriptionResult(openModels: true)),
              child: Text(context.uiText('Mở Quản lý Model AI')),
            ),
          if (_running)
            TextButton(
              onPressed: _cancelling ? null : () {
                setState(() => _cancelling = true);
                unawaited(_job.cancel());
              },
              child: Text(context.uiText('Hủy')),
            )
          else
            TextButton(onPressed: () => Navigator.pop(context), child: Text(context.uiText('Đóng'))),
        ],
      ),
    );
  }
}
