import 'package:in4up/core/language/localized_material.dart';

import '../services/subtitle_parser.dart';

Future<SubtitleCue?> showVideoSubtitleEditDialog(
  BuildContext context,
  SubtitleCue cue,
  Duration duration,
) => showDialog<SubtitleCue>(
      context: context,
      builder: (_) => _EditDialog(cue: cue, duration: duration),
    );

class _EditDialog extends StatefulWidget {
  const _EditDialog({required this.cue, required this.duration});
  final SubtitleCue cue;
  final Duration duration;

  @override
  State<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends State<_EditDialog> {
  late final TextEditingController _text;
  late final TextEditingController _start;
  late final TextEditingController _end;
  bool _invalid = false;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: widget.cue.text);
    _start = TextEditingController(text: (widget.cue.start.inMilliseconds / 1000).toStringAsFixed(3));
    _end = TextEditingController(text: (widget.cue.end.inMilliseconds / 1000).toStringAsFixed(3));
  }

  @override
  void dispose() {
    _text.dispose();
    _start.dispose();
    _end.dispose();
    super.dispose();
  }

  void _save() {
    final start = double.tryParse(_start.text.trim().replaceAll(',', '.'));
    final end = double.tryParse(_end.text.trim().replaceAll(',', '.'));
    final text = _text.text.trim();
    if (start == null || end == null || !start.isFinite || !end.isFinite ||
        start < 0 || end <= start || text.isEmpty ||
        (widget.duration > Duration.zero && end * 1000 > widget.duration.inMilliseconds)) {
      setState(() => _invalid = true);
      return;
    }
    final startMs = (start * 1000).round();
    final endMs = (end * 1000).round();
    if (endMs <= startMs) {
      setState(() => _invalid = true);
      return;
    }
    Navigator.pop(context, SubtitleCue(
      start: Duration(milliseconds: startMs),
      end: Duration(milliseconds: endMs),
      text: text,
    ));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(context.uiText('Chỉnh sửa')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: _text, maxLines: 4, minLines: 1,
                  decoration: InputDecoration(labelText: context.uiText('Nội dung'))),
              TextField(controller: _start, keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: context.uiText('Bắt đầu (giây)'))),
              TextField(controller: _end, keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: context.uiText('Kết thúc (giây)'))),
              if (_invalid) Text(context.uiText('Kiểm tra nội dung và thời gian câu.')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(context.uiText('Hủy'))),
          FilledButton(onPressed: _save, child: Text(context.uiText('Lưu'))),
        ],
      );
}
