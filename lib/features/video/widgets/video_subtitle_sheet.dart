import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart' as material;
import 'package:in4up/core/language/localized_material.dart';
import 'package:video_player/video_player.dart';

import '../services/subtitle_parser.dart';
import '../services/video_cue_translation_session.dart';

/// A source-independent view; the player remains the playback clock.
class VideoSubtitleSheet extends StatefulWidget {
  const VideoSubtitleSheet({
    super.key,
    required this.cues,
    required this.player,
    required this.onSeek,
    this.onCreateInListen,
    this.onGenerate,
    this.onEdit,
    this.onStudy,
    this.translateCue,
    this.translationTarget,
    this.translationKey,
    this.initialTranslation,
    this.onTranslationChanged,
    this.onToggleSource,
    this.onRestorePrevious,
    this.usingGenerated = false,
  });

  final List<SubtitleCue> cues;
  final ValueListenable<VideoPlayerValue> player;
  final ValueChanged<Duration> onSeek;
  final VoidCallback? onCreateInListen;
  final VoidCallback? onGenerate;
  final ValueChanged<int>? onEdit;
  final ValueChanged<int>? onStudy;
  final Future<String?> Function(String text)? translateCue;
  final String? translationTarget;
  final String? translationKey;
  final VideoCueTranslationSnapshot? initialTranslation;
  final ValueChanged<VideoCueTranslationSnapshot>? onTranslationChanged;
  final VoidCallback? onToggleSource;
  final VoidCallback? onRestorePrevious;
  final bool usingGenerated;

  @override
  State<VideoSubtitleSheet> createState() => _VideoSubtitleSheetState();
}

class _VideoSubtitleSheetState extends State<VideoSubtitleSheet> {
  late VideoCueTranslationSession _session;
  late List<(Duration, Duration, String)> _sourceIdentity;
  bool _showTranslations = true;

  List<(Duration, Duration, String)> _identity(List<SubtitleCue> cues) => [
    for (final cue in cues) (cue.start, cue.end, cue.text),
  ];

  void _makeSession() {
    _sourceIdentity = _identity(widget.cues);
    final previous = widget.initialTranslation;
    final usable = previous != null && previous.matches(widget.cues, widget.translationKey ?? '');
    _showTranslations = usable ? previous!.visible : true;
    _session = VideoCueTranslationSession(
      widget.cues.map((cue) => cue.text).toList(),
      initial: usable ? previous!.translations : null,
    );
    _session.addListener(_onSessionChanged);
  }

  void _publishTranslation() {
    widget.onTranslationChanged?.call(VideoCueTranslationSnapshot(
      cues: widget.cues,
      languageKey: widget.translationKey ?? '',
      translations: _session.translations,
      visible: _showTranslations,
    ));
  }

  void _onSessionChanged() {
    if (!mounted) return;
    setState(() {});
    _publishTranslation();
  }

  @override
  void initState() {
    super.initState();
    _makeSession();
  }

  @override
  void didUpdateWidget(covariant VideoSubtitleSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    final current = _identity(widget.cues);
    final sourceChanged = current.length != _sourceIdentity.length ||
        List.generate(current.length, (i) => current[i] != _sourceIdentity[i]).any((x) => x);
    if (sourceChanged || oldWidget.translationTarget != widget.translationTarget ||
        oldWidget.translationKey != widget.translationKey) {
      _session.removeListener(_onSessionChanged);
      _session.dispose();
      _makeSession();
    }
  }

  @override
  void dispose() {
    _session.removeListener(_onSessionChanged);
    _session.dispose();
    super.dispose();
  }

  Future<void> _confirmAndTranslate() async {
    final translate = widget.translateCue;
    if (translate == null || _session.running) return;
    final session = _session;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.uiText('Dịch phụ đề')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(dialogContext.uiText('Các câu được dịch lần lượt và có thể dùng mạng. Bản dịch hiển thị tạm, không sửa phụ đề. Khi hủy, yêu cầu đang chạy có thể chưa dừng ngay.')),
            if (widget.translationTarget != null) ...[
              const SizedBox(height: 8),
              material.Text(widget.translationTarget!),
            ],
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: Text(dialogContext.uiText('Hủy'))),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: Text(dialogContext.uiText('Dịch'))),
        ],
      ),
    );
    if (!mounted || confirmed != true || !identical(session, _session)) return;
    setState(() => _showTranslations = true);
    _publishTranslation();
    unawaited(session.start(translate));
  }

  static String _time(Duration value) {
    final totalSeconds = value.inSeconds;
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    final minutes = (totalSeconds ~/ 60 % 60).toString().padLeft(2, '0');
    final hours = totalSeconds ~/ 3600;
    return hours > 0 ? '$hours:$minutes:$seconds' : '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          ListTile(
            title: Text(context.uiText('Phụ đề')),
            trailing: IconButton(
              tooltip: context.uiText('Đóng'),
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.pop(context),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              children: [
                if (widget.translateCue != null && widget.cues.isNotEmpty &&
                    _session.translatedCount < _session.total)
                  TextButton.icon(
                    onPressed: _session.running ? null : _confirmAndTranslate,
                    icon: const Icon(Icons.translate),
                    label: Text(context.uiText(_session.translatedCount > 0 ? 'Dịch tiếp' : 'Dịch phụ đề')),
                  ),
                if (_session.translatedCount > 0)
                  TextButton(
                    onPressed: () {
                      setState(() => _showTranslations = !_showTranslations);
                      _publishTranslation();
                    },
                    child: Text(context.uiText(_showTranslations ? 'Ẩn bản dịch' : 'Hiện bản dịch')),
                  ),
                if (_session.running)
                  TextButton(
                    onPressed: _session.cancelling ? null : _session.cancel,
                    child: Text(context.uiText(_session.cancelling ? 'Đang hủy...' : 'Hủy')),
                  ),
                if (widget.onGenerate != null)
                  TextButton.icon(
                    onPressed: widget.onGenerate,
                    icon: const Icon(Icons.auto_awesome),
                    label: Text(context.uiText('Tạo lời')),
                  ),
                if (widget.onToggleSource != null)
                  TextButton(
                    onPressed: widget.onToggleSource,
                    child: Text(context.uiText(widget.usingGenerated ? 'Bản gốc' : 'Lời tạo tự động')),
                  ),
                if (widget.onRestorePrevious != null)
                  TextButton(
                    onPressed: widget.onRestorePrevious,
                    child: Text(context.uiText('Khôi phục lời trước')),
                  ),
                if (widget.onCreateInListen != null)
                  TextButton.icon(
                    onPressed: widget.onCreateInListen,
                    icon: const Icon(Icons.graphic_eq),
                    label: Text(context.uiText('Tạo lời trong tab Nghe')),
                  ),
              ],
            ),
          ),
          if (widget.usingGenerated)
            Text(context.uiText('Lời tạo tự động')),
          if (_session.running)
            LinearProgressIndicator(value: _session.total == 0 ? null : _session.processed / _session.total),
          if (_showTranslations && _session.translatedCount > 0 && widget.translationTarget != null)
            material.Text(widget.translationTarget!),
          if (!_session.running && _session.failed > 0)
            Text(context.uiText('Một số câu chưa dịch được hoặc trùng ngôn ngữ đích. Hãy kiểm tra cài đặt rồi thử lại.')),
          const Divider(height: 1),
          Expanded(
            child: widget.cues.isEmpty
                ? Center(child: Text(context.uiText('Không có phụ đề')))
                : ValueListenableBuilder<VideoPlayerValue>(
                    valueListenable: widget.player,
                    builder: (context, value, _) {
                      final active = SubtitleParser.cueAt(widget.cues, value.position);
                      return ListView.builder(
                        itemCount: widget.cues.length,
                        itemBuilder: (context, index) {
                          final cue = widget.cues[index];
                          return ListTile(
                            selected: identical(cue, active),
                            leading: material.Text(_time(cue.start)),
                            // Subtitle text and translations are content, not chrome.
                            title: material.Text(cue.text),
                            subtitle: !_showTranslations || _session.translationAt(index) == null
                                ? null : material.Text(_session.translationAt(index)!),
                            trailing: widget.onEdit == null && widget.onStudy == null ? null : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (widget.onStudy != null)
                                  IconButton(
                                    tooltip: context.uiText('Học câu'),
                                    icon: const Icon(Icons.school_outlined),
                                    onPressed: () => widget.onStudy!(index),
                                  ),
                                if (widget.onEdit != null)
                                  IconButton(
                                    tooltip: context.uiText('Chỉnh sửa'),
                                    icon: const Icon(Icons.edit_outlined),
                                    onPressed: () => widget.onEdit!(index),
                                  ),
                              ],
                            ),
                            onTap: () => widget.onSeek(cue.start),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
