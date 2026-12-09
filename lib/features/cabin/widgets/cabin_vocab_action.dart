import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/providers/vocabulary_provider.dart';
import 'package:in4up/models/vocabulary_type.dart';
import 'package:in4up/widgets/vocab_quick_save_sheet.dart';
import 'package:provider/provider.dart';

import '../models/cabin_session.dart';
import '../services/cabin_vocab_bridge.dart';

class CabinVocabAction extends StatefulWidget {
  const CabinVocabAction({super.key, required this.session, required this.entry,
      required this.beforeOpen});
  final CabinSession session;
  final CabinTranscriptEntry entry;
  final Future<void> Function() beforeOpen;

  @override
  State<CabinVocabAction> createState() => _CabinVocabActionState();
}

class _CabinVocabActionState extends State<CabinVocabAction> {
  bool _busy = false;

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.beforeOpen();
      if (!mounted) return;
      final selection = await showDialog<String>(context: context,
          builder: (_) => _CabinVocabSelectionDialog(session: widget.session, entry: widget.entry));
      if (selection == null || !mounted) return;
      final capture = const CabinVocabBridge().capture(session: widget.session,
          entry: widget.entry, selectedText: selection);
      final provider = context.read<VocabularyProvider>();
      final existing = provider.findByWord(capture.text);
      final details = await VocabQuickSaveSheet.show(context,
        word: capture.text, meaning: existing?.meaning ?? '',
        phonetic: existing?.phonetic ?? '',
        example: existing?.example ?? widget.entry.sourceText,
        sourceContext: widget.entry.sourceText,
        language: capture.language,
        initialType: existing?.vocabType,
      );
      if (details == null || !mounted) return;
      final savedWord = const CabinVocabBridge().save(provider: provider,
          capture: capture,
          meaning: details.meaning, phonetic: details.phonetic, example: details.example,
          canonicalText: details.canonicalText, forceType: details.type,
          applyTypeToExisting: details.applyTypeToExisting,
          forceIndependent: details.type != VocabularyType.word);
      // VOCAB-IMG-002: ảnh người dùng chọn trong sheet phải được LƯU. Trước bản
      // vá này 4/5 call site bỏ qua `details.imageUrl` ⇒ ảnh bị mất im lặng.
      if ((details.imageUrl ?? '').isNotEmpty) {
        provider.updateImageUrl(savedWord.id, details.imageUrl);
      }
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.uiText('Đã lưu từ/cụm từ kèm nguồn Cabin.'))));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.uiText('Lỗi'))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: _busy || widget.entry.sourceText.trim().isEmpty ? null : _save,
    icon: const Icon(Icons.playlist_add),
    label: Text(context.uiText('Lưu từ/cụm từ từ Cabin')),
  );
}


class _CabinVocabSelectionDialog extends StatefulWidget {
  const _CabinVocabSelectionDialog({required this.session, required this.entry});
  final CabinSession session;
  final CabinTranscriptEntry entry;

  @override
  State<_CabinVocabSelectionDialog> createState() => _CabinVocabSelectionDialogState();
}

class _CabinVocabSelectionDialogState extends State<_CabinVocabSelectionDialog> {
  final _controller = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.uiText('Lưu từ/cụm từ từ Cabin')),
    content: SingleChildScrollView(child: Form(key: _formKey, child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SelectableText(widget.entry.sourceText),
        const SizedBox(height: 12),
        Text(context.uiText('Bản sao văn bản được lưu riêng; xóa phiên Cabin không xóa từ đã lưu.')),
        const SizedBox(height: 12),
        TextFormField(controller: _controller, maxLength: 120,
          decoration: InputDecoration(labelText: context.uiText('Từ/cụm từ trong câu nguồn')),
          validator: (value) {
            try {
              const CabinVocabBridge().capture(session: widget.session,
                  entry: widget.entry, selectedText: value ?? '');
              return null;
            } on ArgumentError {
              return context.uiText('Nhập đúng một từ/cụm có trong câu nguồn.');
            }
          },
        ),
      ],
    ))),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: Text(context.uiText('Huỷ'))),
      FilledButton(onPressed: () {
        if (_formKey.currentState!.validate()) Navigator.pop(context, _controller.text.trim());
      }, child: Text(context.uiText('Tiếp tục'))),
    ],
  );
}
