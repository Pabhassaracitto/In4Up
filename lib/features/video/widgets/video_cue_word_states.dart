import 'dart:async';

import 'package:in4up/core/language/localized_material.dart';

import '../../youtube/models/yt_subtitle.dart' show WordState;
import '../../youtube/services/yt_word_state_store.dart';

/// Explicit user-selected text only. Uses the existing YouTube state store;
/// it does not infer language, create vocabulary entries or edit Read scores.
class VideoCueWordStates extends StatefulWidget {
  const VideoCueWordStates({super.key, required this.selection, required this.store});
  final String selection;
  final YtWordStateStore store;

  @override
  State<VideoCueWordStates> createState() => _VideoCueWordStatesState();
}

class _VideoCueWordStatesState extends State<VideoCueWordStates> {
  bool _loading = true;
  bool _saving = false;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_changed);
    unawaited(_refresh());
  }

  @override
  void didUpdateWidget(covariant VideoCueWordStates oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.store != widget.store) {
      oldWidget.store.removeListener(_changed);
      widget.store.addListener(_changed);
      _loading = true;
      unawaited(_refresh());
    }
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _refresh() async {
    final store = widget.store;
    try {
      await store.refresh();
      if (mounted && identical(store, widget.store)) setState(() { _loading = false; _error = false; });
    } catch (_) {
      if (mounted && identical(store, widget.store)) setState(() { _loading = false; _error = true; });
    }
  }

  Future<void> _set(WordState selected) async {
    if (_loading || _saving) return;
    final store = widget.store;
    final text = widget.selection;
    final previous = store.stateOf(text);
    final next = previous == selected ? WordState.unknown : selected;
    setState(() { _saving = true; _error = false; });
    try {
      await store.setStateFor(text, next);
    } catch (_) {
      if (mounted && identical(store, widget.store)) setState(() => _error = true);
    } finally {
      if (mounted && identical(store, widget.store)) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    widget.store.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.store.stateOf(widget.selection);
    Widget button(WordState value, IconData icon, String label) => Semantics(
      selected: state == value,
      child: TextButton.icon(
        onPressed: _loading || _saving ? null : () => _set(value),
        style: state == value ? TextButton.styleFrom(
          backgroundColor: Theme.of(context).colorScheme.primaryContainer,
        ) : null,
        icon: Icon(icon),
        label: Text(context.uiText(label)),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(context.uiText('Trạng thái dùng chung với YouTube; không đổi độ khó trong tab Đọc.')),
        Text(context.uiText('Chạm lại trạng thái đã chọn để bỏ đánh dấu.')),
        if (_loading) const LinearProgressIndicator(),
        if (_error) Text(context.uiText('Không đọc hoặc lưu được trạng thái từ. Hãy thử lại.')),
        Wrap(spacing: 8, children: [
          button(WordState.known, Icons.check_circle_outline, 'Đã biết'),
          button(WordState.learning, Icons.menu_book_outlined, 'Đang học'),
          button(WordState.ignored, Icons.visibility_off_outlined, 'Bỏ qua'),
        ]),
      ],
    );
  }
}
