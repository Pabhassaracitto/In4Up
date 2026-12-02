import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart' as material;
import 'package:in4up/core/language/localized_material.dart';
import 'package:video_player/video_player.dart';

import '../services/subtitle_parser.dart';

/// A read-only, source-independent view of the player's subtitle cues.
/// The video player remains the single source of truth for playback time.
class VideoSubtitleSheet extends StatelessWidget {
  const VideoSubtitleSheet({
    super.key,
    required this.cues,
    required this.player,
    required this.onSeek,
    this.onCreateInListen,
    this.onGenerate,
    this.onEdit,
    this.onStudy,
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
  final VoidCallback? onToggleSource;
  final VoidCallback? onRestorePrevious;
  final bool usingGenerated;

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
                if (onGenerate != null)
                  TextButton.icon(
                    onPressed: onGenerate,
                    icon: const Icon(Icons.auto_awesome),
                    label: Text(context.uiText('Tạo lời')),
                  ),
                if (onToggleSource != null)
                  TextButton(
                    onPressed: onToggleSource,
                    child: Text(context.uiText(usingGenerated ? 'Bản gốc' : 'Lời tạo tự động')),
                  ),
                if (onRestorePrevious != null)
                  TextButton(
                    onPressed: onRestorePrevious,
                    child: Text(context.uiText('Khôi phục lời trước')),
                  ),
                if (onCreateInListen != null)
                  TextButton.icon(
                    onPressed: onCreateInListen,
                    icon: const Icon(Icons.graphic_eq),
                    label: Text(context.uiText('Tạo lời trong tab Nghe')),
                  ),
              ],
            ),
          ),
          if (usingGenerated)
            Text(context.uiText('Lời tạo tự động')),
          const Divider(height: 1),
          Expanded(
            child: cues.isEmpty
                ? Center(child: Text(context.uiText('Không có phụ đề')))
                : ValueListenableBuilder<VideoPlayerValue>(
                    valueListenable: player,
                    builder: (context, value, _) {
                      final active = SubtitleParser.cueAt(cues, value.position);
                      return ListView.builder(
                        itemCount: cues.length,
                        itemBuilder: (context, index) {
                          final cue = cues[index];
                          return ListTile(
                            selected: identical(cue, active),
                            leading: material.Text(_time(cue.start)),
                            // Subtitle text is user content, not UI chrome.
                            title: material.Text(cue.text),
                            trailing: onEdit == null && onStudy == null ? null : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (onStudy != null)
                                  IconButton(
                                    tooltip: context.uiText('Học câu'),
                                    icon: const Icon(Icons.school_outlined),
                                    onPressed: () => onStudy!(index),
                                  ),
                                if (onEdit != null)
                                  IconButton(
                                    tooltip: context.uiText('Chỉnh sửa'),
                                    icon: const Icon(Icons.edit_outlined),
                                    onPressed: () => onEdit!(index),
                                  ),
                              ],
                            ),
                            onTap: () => onSeek(cue.start),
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
