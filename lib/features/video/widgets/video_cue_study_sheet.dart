import 'package:flutter/material.dart' as material;
import 'package:flutter/services.dart';
import 'package:in4up/core/language/localized_material.dart';

import '../../dictionary/widgets/dictionary_selection_action.dart';
import '../../youtube/services/yt_word_state_store.dart';
import '../services/video_cue_sample_session.dart';
import 'video_cue_word_states.dart';

/// A local selection over one cue. It never writes to the Read document or
/// modifies the source subtitle. A collapsed selection translates the cue.
class VideoCueStudySheet extends StatefulWidget {
  const VideoCueStudySheet({
    super.key,
    required this.text,
    required this.onDictionary,
    required this.onTranslate,
    this.wordStateStore,
    this.sampleSession,
  });

  final String text;
  final ValueChanged<String> onDictionary;
  final ValueChanged<String> onTranslate;
  final YtWordStateStore? wordStateStore;
  final VideoCueSampleSession? sampleSession;

  @override
  State<VideoCueStudySheet> createState() => _VideoCueStudySheetState();
}

class _VideoCueStudySheetState extends State<VideoCueStudySheet> {
  String? _selection;

  void _selectionChanged(TextSelection selection, SelectionChangedCause? cause) {
    final start = selection.start;
    final end = selection.end;
    final text = widget.text;
    final selected = start >= 0 && end > start && end <= text.length
        ? text.substring(start, end).trim()
        : '';
    setState(() => _selection = selected.isEmpty ? null : selected);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.uiText('Học câu'), style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            Text(context.uiText('Chọn từ hoặc cụm để tra; dịch dùng phần đã chọn hoặc cả câu và có thể sử dụng mạng.')),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    material.SelectableText(widget.text, onSelectionChanged: _selectionChanged),
                    if (widget.sampleSession != null) ...[
                      const SizedBox(height: 12),
                      _VideoCueSampleControls(session: widget.sampleSession!),
                    ],
                    if (_selection != null && widget.wordStateStore != null &&
                        dictionarySelectionQuery(_selection!) != null) ...[
                      const SizedBox(height: 12),
                      VideoCueWordStates(selection: _selection!, store: widget.wordStateStore!),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                TextButton.icon(
                  onPressed: _selection == null ? null : () => widget.onDictionary(_selection!),
                  icon: const Icon(Icons.menu_book),
                  label: Text(context.uiText('Tra từ điển')),
                ),
                TextButton.icon(
                  onPressed: widget.text.trim().isEmpty
                      ? null : () => widget.onTranslate(_selection ?? widget.text),
                  icon: const Icon(Icons.translate),
                  label: Text(context.uiText('Dịch')),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(context.uiText('Đóng')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _VideoCueSampleControls extends StatelessWidget {
  const _VideoCueSampleControls({required this.session});
  final VideoCueSampleSession session;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(context.uiText('Nghe câu mẫu rồi tự nhại lại. Chưa ghi âm hoặc chấm phát âm.')),
          TextButton.icon(
            onPressed: session.busy ? null : () {
              if (session.playing) {
                session.stop();
              } else {
                session.play();
              }
            },
            icon: Icon(session.playing ? Icons.stop : Icons.headphones),
            label: Text(context.uiText(session.playing ? 'Dừng mẫu' : 'Nghe câu mẫu')),
          ),
          if (session.phase == VideoCueSamplePhase.error)
            Text(context.uiText('Không phát được câu mẫu. Hãy thử lại.')),
        ],
      ),
    );
  }
}
