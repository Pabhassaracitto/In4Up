import 'package:in4up/core/language/localized_material.dart';
import 'package:in4up/features/learn_by_heart/controllers/learn_by_heart_provider.dart';
import 'package:in4up/features/learn_by_heart/screens/active_recall_screen.dart';
import 'package:provider/provider.dart';

import '../models/cabin_session.dart';
import '../services/cabin_study_bridge.dart';

/// Shared by saved-session review and the non-scoring practice screen.
class CabinStudyAction extends StatefulWidget {
  const CabinStudyAction({super.key, required this.session, required this.entry,
      required this.beforeOpen});
  final CabinSession session;
  final CabinTranscriptEntry entry;
  final Future<void> Function() beforeOpen;

  @override
  State<CabinStudyAction> createState() => _CabinStudyActionState();
}

class _CabinStudyActionState extends State<CabinStudyAction> {
  bool _busy = false;

  Future<void> _open() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.beforeOpen();
      if (!mounted) return;
      final approved = await showDialog<bool>(context: context,
        builder: (context) => AlertDialog(
          title: Text(context.uiText('Thêm vào Thuộc Lòng')),
          content: Text(context.uiText('Tạo bản sao văn bản để ôn tập; không sao chép âm thanh. Xóa phiên Cabin không xóa bản sao này.')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false),
                child: Text(context.uiText('Huỷ'))),
            FilledButton(onPressed: () => Navigator.pop(context, true),
                child: Text(context.uiText('Tiếp tục'))),
          ],
        ));
      if (approved != true || !mounted) return;
      final provider = context.read<LearnByHeartProvider>();
      await provider.loadData();
      if (!mounted) return;
      final item = const CabinStudyBridge().prepare(session: widget.session,
          entry: widget.entry, existing: provider.allItems);
      if (!provider.allItems.any((existing) => existing.id == item.id)) {
        await provider.saveItem(item);
      }
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => ActiveRecallScreen(item: item)));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.uiText('Lỗi'))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: _busy || widget.entry.sourceText.trim().isEmpty ? null : _open,
    icon: const Icon(Icons.bookmark_add_outlined),
    label: Text(context.uiText('Thêm vào Thuộc Lòng')),
  );
}
